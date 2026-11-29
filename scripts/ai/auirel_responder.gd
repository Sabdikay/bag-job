class_name AuirelResponder
extends AuirelAmbientActor
## Keeps the local patrol and door schedules until dispatch identifies a shooter.

const PISTOL_SCENE := preload("res://scenes/objects/pistol_weapon.tscn")
const ResponderPistol := preload("res://scripts/gameplay/responder_pistol.gd")
const BouncerPunch := preload("res://scripts/presentation/bouncer_punch.gd")
const PISTOL_MOUNT := Transform3D(Basis(Vector3(0.9023963, -0.3467142, -0.2558708),
	Vector3(-0.2899571, -0.0493298, -0.9557674), Vector3(0.3187562, 0.9366727, -0.1450474)),
	Vector3(-0.0252791, 0.0434564, -0.0083781))
const STORE_BOUNDS := Rect2(-16.5, -28.7, 32.5, 21.7)
const PUNCH_DURATION := 0.57
const PUNCH_CONTACT := PUNCH_DURATION * 0.49
const PUNCH_RANGE := 1.23
const FIRE_RANGE := 13.5

signal punch_landed

var sidearm: PistolWeapon
var _aim: PistolBodyAim
var _punch: BouncerPunch
var _suspect: CharacterBody3D
var _last_known := Vector3.ZERO
var _search_time := 0.0
var _repath_time := 0.0
var _action_delay := 0.0
var _alert_time := 0.0
var _punch_time := 0.0
var _returning := false


func _ready() -> void:
	super._ready()
	var skeleton := (persona.get_node("DamageHitboxes") as HumanoidHitboxController).get_skeleton()
	if role in [&"officer", &"security"]:
		var mount := BoneAttachment3D.new()
		mount.name = "ServicePistolMount"
		mount.bone_name = &"RightHand"
		skeleton.add_child(mount)
		var weapon := PISTOL_SCENE.instantiate()
		weapon.set_script(ResponderPistol)
		sidearm = weapon as PistolWeapon
		sidearm.grip_root = ^"Recoil"
		sidearm.transform = PISTOL_MOUNT
		mount.add_child(sidearm)
		weapon.clear_aim = _clear_shot
		sidearm.shot_fired.connect(_on_fire)
		_aim = PistolBodyAim.new()
		_aim.active = false
		skeleton.add_child(_aim)
		_aim.setup_world_pistol(mount, sidearm)
	else:
		_punch = BouncerPunch.new()
		_punch.active = false
		skeleton.add_child(_punch)


func respond(point: Vector3, suspect: CharacterBody3D) -> void:
	if mode == &"dead" or persona.is_knocked_out() or persona.is_flash_blind():
		return
	if global_position.distance_to(point) > 26.0 and role in [&"bouncer", &"bouncer2"]:
		return
	if not is_instance_valid(_suspect):
		_alert_time = 1.65 if role == &"security" else 0.62
		_action_delay = 0.60
		_repath_time = 0.0
		_moving = false
	_suspect = suspect
	_last_known = point
	_search_time = maxf(32.0, global_position.distance_to(point) / _response_speed() + 16.0)
	_returning = false


func react_to_shot(point: Vector3, noise_scale: float = 1.0) -> void:
	if _search_time <= 0.0 and not _returning:
		super.react_to_shot(point, noise_scale)


func interact(actor: CharacterBody3D) -> bool:
	return _search_time <= 0.0 and not _returning and super.interact(actor)


func uses_public_routes() -> bool:
	return _search_time <= 0.0 and not _returning and super.uses_public_routes()


func can_route_through(point: Vector3) -> bool:
	return _search_time > 0.0 or _returning or super.can_route_through(point)


func _travel_speed() -> float:
	return _response_speed() if mode == &"responding" else super._travel_speed()


func _response_speed() -> float:
	return 2.2 if role == &"officer" else 1.7


func _physics_process(delta: float) -> void:
	if mode == &"dead" or persona.is_knocked_out() or persona.is_flash_blind():
		if _punch != null:
			_punch.active = false
			_punch_time = 0.0
		_set_pistol_pose(false)
		super._physics_process(delta)
		return
	_repath_time = maxf(0, _repath_time - delta)
	if _search_time > 0.0:
		_alert_time = maxf(0, _alert_time - delta)
		if _alert_time <= 0.0:
			_update_response(delta)
	elif _returning:
		_return_to_schedule()
	super._physics_process(delta)


func _update_response(delta: float) -> void:
	if not is_instance_valid(_suspect) or _suspect._is_dead:
		_stand_down()
		return
	var sees_suspect := global_position.distance_to(_suspect.global_position) < 22.0 \
		and _clear_line(global_position + Vector3.UP * (profile.body_height - 0.20), _aim_point())
	if sees_suspect:
		_last_known = _suspect.global_position
		_search_time = 32.0
	else:
		_search_time = maxf(0, _search_time - delta)
	if _search_time <= 0.0:
		_stand_down()
		return
	_remaining = maxf(_remaining, 2.0)
	_action_delay = maxf(0.0, _action_delay - delta)
	var distance := global_position.distance_to(_last_known)
	if sidearm != null:
		_update_pistol(delta, sees_suspect)
		if sees_suspect and distance <= FIRE_RANGE:
			_hold_target()
			_engage_pistol()
			return
	elif _punch_time > 0.0 or (sees_suspect and distance <= PUNCH_RANGE):
		_hold_target()
		_update_punch(delta, sees_suspect and distance <= PUNCH_RANGE)
		return
	mode = &"responding"
	_follow_point(_last_known)


func _hold_target() -> void:
	mode = &"combat"
	_moving = false
	_focus = _suspect
	_play(&"Idle_loop" if role == &"officer" else &"Idle")


func _follow_point(point: Vector3) -> void:
	if _repath_time > 0.0:
		return
	_repath_time = 0.85
	var goal := point
	var doors := get_tree().current_scene.get_node_or_null("FrontDoors") as AuirelRearDoors
	var from_store := STORE_BOUNDS.has_point(Vector2(global_position.x, global_position.z))
	var to_store := STORE_BOUNDS.has_point(Vector2(point.x, point.z))
	if doors != null and from_store != to_store:
		if doors.open_fraction < 0.9:
			if not doors.target_open:
				doors.request_toggle(self)
			goal = doors.global_position + Vector3.BACK * (-1.75 if from_store else 1.75)
		else:
			navigation.refresh_near(doors.global_position)
	if _moving and destination.distance_to(goal) < 0.60:
		return
	_focus = null
	_pending_line = ""
	_pending_clip = &"Idle_loop" if role == &"officer" else &"Idle"
	_travel_clip = &"Walk_loop" if role == &"officer" else &"Walk"
	_pending_seconds = 2.0
	_face = global_basis.z
	_go_to(goal)


func _set_pistol_pose(raised: bool) -> void:
	if _aim == null:
		return
	if raised and not sidearm.is_active():
		sidearm.activate(self)
		_aim.aim_direction = global_basis.z
		_aim.influence = 0.0
	elif not raised and sidearm.is_active():
		sidearm.deactivate()
	_aim.active = raised


func _update_pistol(delta: float, sees_suspect: bool) -> void:
	_set_pistol_pose(true)
	_aim.influence = move_toward(_aim.influence, 1.0, delta * 4.0)
	var direction := (global_position + Vector3.UP * 1.35).direction_to(_aim_point()) if sees_suspect else global_basis.z
	_aim.aim_direction = _aim.aim_direction.lerp(direction, minf(delta * 10.0, 1.0)).normalized()
	_aim.ads_weight = move_toward(_aim.ads_weight, 0.8 if sees_suspect else 0.0, delta * 5.0)
	_aim.pullback = move_toward(_aim.pullback, 0.0 if sees_suspect else 0.72, delta * 5.0)
	_aim.sample_weapon(sidearm.get_magazine_reload_time(), minf(_aim.shot_age + delta, 1.0))


func _engage_pistol() -> void:
	if sidearm.is_firing_or_reloading() or _action_delay > 0.0:
		return
	if sidearm.pistol.ammo == 0:
		sidearm.reload()
	elif not _clear_shot(sidearm.pistol.get_aim_transform()).is_zero_approx():
		sidearm.pull_trigger()
		sidearm.release_trigger()
		_action_delay = 1.40 if role == &"officer" else 1.65


func _on_fire(origin: Vector3) -> void:
	_aim.shot_age = 0.0
	director.report_shot(origin, self)


func _update_punch(delta: float, in_range: bool) -> void:
	if _punch_time <= 0.0 and _action_delay <= 0.0 and in_range:
		_punch_time = PUNCH_DURATION
		_punch.left = not _punch.left
		_punch.active = true
	if _punch_time <= 0.0:
		return
	var previous := PUNCH_DURATION - _punch_time
	_punch_time = maxf(0.0, _punch_time - delta)
	var elapsed := PUNCH_DURATION - _punch_time
	_punch.progress = elapsed / PUNCH_DURATION
	if previous < PUNCH_CONTACT and elapsed >= PUNCH_CONTACT and in_range:
		var forward := global_position.direction_to(_suspect.global_position)
		if global_basis.z.dot(forward) >= 0.65:
			_suspect.apply_weapon_damage(12.0, "melee")
			punch_landed.emit()
	if _punch_time <= 0.0:
		_punch.active = false
		_action_delay = 0.72


func _aim_point() -> Vector3:
	return _suspect.global_position + Vector3.UP * (0.78 if _suspect.is_crouching else 1.10)


func _clear_line(from: Vector3, to: Vector3) -> bool:
	if GrenadeBurst.blocks_sight(self, from, to):
		return false
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1 | CarryableLoot.PHYSICS_LAYER, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.collider == _suspect


func _clear_shot(muzzle: Transform3D) -> Vector3:
	if mode != &"combat" or not is_instance_valid(_suspect) or _suspect._is_dead \
			or persona.is_knocked_out() or persona.is_flash_blind():
		return Vector3.ZERO
	var point := _aim_point()
	var direction := muzzle.origin.direction_to(point)
	if muzzle.origin.distance_to(point) > FIRE_RANGE or direction.dot(-muzzle.basis.z.normalized()) < 0.72:
		return Vector3.ZERO
	return direction if _clear_line(muzzle.origin, point) else Vector3.ZERO


func _stand_down() -> void:
	_set_pistol_pose(false)
	if _punch != null:
		_punch.active = false
		_punch_time = 0.0
	_suspect = null
	_search_time = 0.0
	_returning = true
	_repath_time = 0.0
	_remaining = 2.0
	_moving = false
	_focus = null
	mode = &"returning"
	_return_to_schedule()


func _return_to_schedule() -> void:
	if _can_resume_schedule():
		_returning = false
		_start_stop(_stop_index)
		return
	_remaining = maxf(_remaining, 2.0)
	var stop := _stops[_stop_index] as Node3D
	_follow_point(stop.global_position)


func _can_resume_schedule() -> bool:
	return super.can_route_through(global_position) and (not super.uses_public_routes() or navigation.is_public(global_position))


func _on_death() -> void:
	_set_pistol_pose(false)
	if _punch != null:
		_punch.active = false
	super._on_death()
