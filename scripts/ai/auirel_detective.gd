class_name AuirelDetective
extends AuirelAmbientActor
## Public patrol with a bounded response to witnessed shots and nearby disturbances.

const HEARING_RANGE := 20.0
const SIGHT_RANGE := 18.0
const FIRE_RANGE := 13.0
const SEARCH_TIME := 6.0

var detective: UndercoverDetective
var _suspect: CharacterBody3D
var _last_known := Vector3.ZERO
var _search_time := 0.0
var _shot_delay := 0.0
var _repath_time := 0.0


func _ready() -> void:
	super._ready()
	detective = persona as UndercoverDetective
	detective.configure_revolver(self, _clear_shot)
	detective.quarter_turned.connect(_turn_at_stop)
	detective.gun.shot_fired.connect(func(origin: Vector3) -> void:
		director.report_shot(origin, self))


func uses_public_routes() -> bool:
	return true


func notice_report(origin: Vector3, source: Node3D) -> void:
	if mode == &"dead" or persona.is_knocked_out() or persona.is_flash_blind():
		return
	if global_position.distance_to(origin) > HEARING_RANGE:
		return
	if source == director.player and _can_see(director.player, true):
		if _suspect == null:
			_shot_delay = 0.8
			say("Detective! Drop the weapon.", 2.6)
		_suspect = director.player
		_last_known = _suspect.global_position
		_search_time = SEARCH_TIME
	elif not is_instance_valid(_suspect):
		notice_incident(origin)


func notice_incident(origin: Vector3) -> void:
	if mode == &"dead" or persona.is_knocked_out() or persona.is_flash_blind() or is_instance_valid(_suspect):
		return
	if global_position.distance_to(origin) > HEARING_RANGE:
		return
	_last_known = origin
	_search_time = SEARCH_TIME + minf(13.0, global_position.distance_to(origin) / 1.9)
	if not detective.gun_drawn:
		_travel_to_report(&"Run", &"Grab")


func _physics_process(delta: float) -> void:
	if mode == &"dead" or persona.is_knocked_out() or persona.is_flash_blind():
		super._physics_process(delta)
		return
	if detective.active_clip() == &"HitReact":
		velocity = Vector3.ZERO
		return
	if _moving and detective.active_clip().is_empty():
		_play(_travel_clip)
	_shot_delay = maxf(0.0, _shot_delay - delta)
	_repath_time = maxf(0.0, _repath_time - delta)
	if _search_time > 0.0 or mode == &"disengage":
		_remaining = maxf(_remaining, 2.0)
		_update_response(delta)
	super._physics_process(delta)


func _update_response(delta: float) -> void:
	if _can_see(_suspect):
		_last_known = _suspect.global_position
		_search_time = SEARCH_TIME
		if global_position.distance_to(_last_known) <= FIRE_RANGE:
			_engage()
		else:
			_follow_report()
		return

	_search_time = maxf(0.0, _search_time - delta)
	if _search_time <= 0.0 or (is_instance_valid(_suspect) and _suspect._is_dead):
		_disengage()
	elif is_instance_valid(_suspect):
		_follow_report()


func _follow_report() -> void:
	# Pursue the last visible position when the shooter disappears behind cover.
	if mode != &"investigate":
		mode = &"investigate"
		_face = global_basis.z
		_focus = null
	if detective.is_action_playing():
		return
	if not detective.gun_drawn:
		_moving = false
		_play(&"Draw")
		return
	var at_report := global_position.distance_to(_last_known) < 0.65
	if at_report:
		_moving = false
		_play(&"ArmedIdle")
	elif _repath_time <= 0.0 and (not _moving or destination.distance_to(_last_known) > 1.1):
		_travel_to_report(&"ArmedWalk", &"ArmedIdle")


func _travel_to_report(travel: StringName, arrival: StringName) -> void:
	mode = &"investigate"
	_focus = null
	_pending_clip = arrival
	_pending_seconds = SEARCH_TIME
	_pending_line = ""
	_travel_clip = travel
	_face = global_basis.z
	_repath_time = 0.9
	_go_to(_last_known)


func _engage() -> void:
	mode = &"combat"
	_moving = false
	_focus = _suspect
	detective.aim_weapon(detective.gun.revolver.get_aim_transform().origin.direction_to(_aim_point(_suspect)))
	if detective.is_action_playing():
		return
	if not detective.gun_drawn:
		_play(&"Draw")
		return
	if detective.gun.revolver.ammo == 0 or detective.gun.revolver.is_reloading():
		_play(&"ArmedIdle")
		detective.gun.reload()
		return
	if detective.active_clip() != &"Aim":
		_play(&"Aim")
		_shot_delay = maxf(0.42, _shot_delay)
		return
	if _shot_delay <= 0.0 and not detective.gun.revolver.is_busy():
		var muzzle := detective.gun.revolver.get_aim_transform()
		if not _clear_shot(muzzle).is_zero_approx():
			_play(&"Fire")
			_shot_delay = 1.25


func _disengage() -> void:
	detective.aim_weapon(Vector3.ZERO)
	_suspect = null
	_search_time = 0.0
	_focus = null
	_moving = false
	mode = &"disengage"
	if detective.is_action_playing() or detective.gun.revolver.is_reloading():
		return
	if detective.gun_drawn:
		_play(&"Holster")
	else:
		_start_stop(_stop_index)


func _can_see(target: CharacterBody3D, needs_facing: bool = false) -> bool:
	if not is_instance_valid(target) or target._is_dead:
		return false
	var eye := global_position + Vector3.UP * 1.45
	var point := _aim_point(target)
	var offset := point - eye
	if offset.length_squared() > SIGHT_RANGE * SIGHT_RANGE:
		return false
	if needs_facing and global_basis.z.dot(offset.normalized()) < 0.35:
		return false
	return _clear_line(eye, point, target)


func _clear_shot(muzzle: Transform3D) -> Vector3:
	if mode != &"combat" or not multiplayer.is_server() or not is_instance_valid(_suspect):
		return Vector3.ZERO
	if persona.is_dead() or persona.is_knocked_out() or persona.is_flash_blind() or _suspect._is_dead:
		return Vector3.ZERO
	var point := _aim_point(_suspect)
	var aim := muzzle.origin.direction_to(point)
	if muzzle.origin.distance_squared_to(point) > FIRE_RANGE * FIRE_RANGE or aim.dot(-muzzle.basis.z.normalized()) < 0.73:
		return Vector3.ZERO
	return aim if _clear_line(muzzle.origin, point, _suspect) else Vector3.ZERO


func _aim_point(target: CharacterBody3D) -> Vector3:
	return target.global_position + Vector3.UP * (0.78 if target.is_crouching else 1.10)


func _clear_line(from: Vector3, to: Vector3, target: CharacterBody3D) -> bool:
	if GrenadeBurst.blocks_sight(self, from, to):
		return false
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | CarryableLoot.PHYSICS_LAYER, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == target


func _arrive() -> void:
	if _pending_clip in [&"TurnLeft", &"TurnRight"]:
		_face = global_basis.z
	super._arrive()


func _turn_at_stop(angle: float) -> void:
	if mode == &"routine" and not _moving:
		rotate_y(angle)
		_face = global_basis.z


func interact(actor: CharacterBody3D) -> bool:
	if mode != &"routine" or persona.is_knocked_out() or _event_cooldown > 0.0 or not can_see_through_smoke(actor):
		return false
	mode = &"badge"
	_moving = false
	_focus = actor
	_remaining = 3.2
	_event_cooldown = 10.0
	_play(&"ShowBadge")
	say("Detective. Everything all right?")
	return true


func get_prompt() -> String:
	return super.get_prompt() if mode == &"routine" else ""
