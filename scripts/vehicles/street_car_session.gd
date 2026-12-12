class_name StreetCarSession
extends Node
## Offline player entry and exit. Keeps on-foot state on the existing player.

const EXIT_FOOT_CLEARANCE := 0.075
const EXIT_MAX_FLOOR_STEP := 0.12
const PLAYER_BOUNDARY_MASK := 1 << 5

@onready var car: StreetCar = get_parent()
@onready var driving_camera: StreetCarCamera = $DrivingCamera
@onready var _hud: CanvasLayer = $DrivingHUD
@onready var _readout: Label = $DrivingHUD/Readout

var occupant: CharacterBody3D
var _avatar: Node3D
var _avatar_pose: StreetCarDriverPose
var _transition: Tween
var _transitioning := false
var _entry_position := Vector3.ZERO
var _notice := ""
var _notice_time := 0.0


func _ready() -> void:
	set_physics_process(false)


func enter(actor: CharacterBody3D) -> bool:
	if occupant != null or is_instance_valid(car.driver) or car.has_seated_crew() \
			or not car.player_accessible or not car.is_stopped() or car.damage.health <= 0.0:
		return false
	if not actor.has_method("begin_vehicle_drive") or not car.door_has_clearance("FL"):
		return false
	if _crosses_player_boundary(actor, actor.global_position + Vector3.UP, car.visuals.seat.global_position):
		return false
	var carrier: LootCarrier = actor.loot_carrier
	if carrier != null and carrier.worn_duffel != null and not car.cargo.has_space():
		actor.show_interaction_message("Both rear seats already have bags")
		return false
	if not actor.begin_vehicle_drive(self):
		return false
	car.cargo.stow_for_driver(carrier)
	occupant = actor
	car.driver = actor
	car.collision_mask |= actor.collision_mask & PLAYER_BOUNDARY_MASK
	car.claim_for_player()
	car.set_transition(true)
	_transitioning = true
	for door: String in ["FR", "RL", "RR"]:
		car.toggle_door(door, false)
	car.toggle_door("FL", true)
	_avatar = actor.make_vehicle_avatar()
	_avatar_pose = StreetCarDriverPose.attach(car, _avatar)
	actor.prepare_avatar_mask(_avatar, _avatar_pose.get_skeleton())
	actor.bind_vehicle_hitboxes(_avatar_pose.get_skeleton())
	PlayerViewLayers.set_head_layer(_avatar, PlayerViewLayers.EXTERNAL_BODY)
	var entry := car.visuals.seat.to_local(actor.global_position)
	entry.x = clampf(entry.x, 0.54, 1.04)
	entry.z = clampf(entry.z, -0.42, 0.30)
	_entry_position = Vector3(entry.x, -0.25, entry.z)
	_avatar.position = _entry_position
	_avatar.rotation.y = PI * 0.5
	_avatar_pose.seated_weight = 0.0
	var visual := _avatar as PlayerAvatarVisual
	var authored_car := visual != null and visual.uses_authored_seat_motion()
	if authored_car:
		visual.sample_car(&"CarEnter", 0.0)
	driving_camera.mode = StreetCarCamera.View.CHASE
	driving_camera.follow(car, 0.0)
	driving_camera.make_current()
	_hud.show()
	_notice_time = 0.0
	set_physics_process(true)
	_transition = create_tween().set_trans(Tween.TRANS_SINE)
	_transition.tween_interval(0.22)
	_transition.tween_method(_sit.bind(&"CarEnter"), 0.0, 1.0, visual.car_enter_duration() if authored_car else 0.46)
	_transition.tween_callback(_finish_entry)
	return true


func _sit(weight: float, clip: StringName = &"") -> void:
	_avatar_pose.seated_weight = weight
	_avatar.position = _entry_position * (1.0 - weight)
	_avatar.rotation.y = (1.0 - weight) * PI * 0.5
	var visual := _avatar as PlayerAvatarVisual
	if visual != null and visual.uses_authored_seat_motion() and not clip.is_empty():
		visual.sample_car(clip, weight if clip == &"CarEnter" else 1.0 - weight)
		_avatar_pose.seated_weight = smoothstep(0.40, 1.0, weight)


func _finish_entry() -> void:
	var visual := _avatar as PlayerAvatarVisual
	if visual != null and visual.uses_authored_seat_motion():
		visual.start_driving()
	car.toggle_door("FL", false)
	car.start_engine()
	car.set_transition(false)
	_transitioning = false


func leave() -> void:
	if _transitioning:
		return
	if not car.is_stopped():
		_show_notice("Stop the car before getting out")
		return
	var exit_point := _find_exit()
	if not exit_point.is_finite():
		_show_notice("No room to get out here")
		return
	_transitioning = true
	car.set_transition(true)
	_avatar_pose.driving_clip = &"Drive"
	var driver_side := car.to_local(exit_point).x >= 0.0
	var door := "FL" if driver_side else "FR"
	car.toggle_door(door, true)
	_transition = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	_transition.tween_interval(0.20)
	var visual := _avatar as PlayerAvatarVisual
	if driver_side:
		_entry_position = Vector3(0.90, -0.25, 0.05)
		_transition.tween_method(_sit.bind(&"CarExit"), 1.0, 0.0, visual.car_exit_duration() if visual != null else 0.37)
	else:
		_transition.tween_interval(0.35)
	_transition.tween_callback(_finish_exit.bind(door))


func _finish_exit(door: String) -> void:
	var stopped := car.is_stopped()
	var verified := _find_exit([door]) if stopped else Vector3.INF
	if not verified.is_finite():
		_sit(1.0)
		var visual := _avatar as PlayerAvatarVisual
		if visual != null and visual.uses_authored_seat_motion():
			visual.start_driving()
		car.toggle_door(door, false)
		car.set_transition(false)
		_transitioning = false
		_show_notice("No room to get out here" if stopped else "Stop the car before getting out")
		return
	_release(verified)
	car.toggle_door(door, false)


func force_exit() -> void:
	if occupant == null:
		return
	var exit := _find_exit()
	if not exit.is_finite():
		exit = car.global_position + Vector3.UP * 2.1
	_release(exit)
	for door: String in StreetCarVisuals.DOORS:
		car.toggle_door(door, false)


func _release(exit: Vector3) -> void:
	if _transition != null and _transition.is_running():
		_transition.kill()
	var player := occupant
	car.protect_exit(player)
	occupant = null
	_avatar.hide()
	_avatar.queue_free()
	_avatar = null
	car.driver = null
	car.collision_mask &= ~PLAYER_BOUNDARY_MASK
	car.visuals.update_driver_mirrors(null)
	car.stop_engine()
	car.set_transition(false)
	_transitioning = false
	set_physics_process(false)
	_hud.hide()
	player.velocity = Vector3.ZERO
	player.end_vehicle_drive(exit, atan2(-car.global_basis.z.x, -car.global_basis.z.z))


func handle_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if _transitioning:
		return
	if event is InputEventMouseMotion:
		driving_camera.orbit(event.relative)
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		leave()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_C:
			driving_camera.switch_view()
		KEY_H:
			car.audio.honk()
		KEY_L:
			car.visuals.headlights_on = not car.visuals.headlights_on
		KEY_Q:
			car.visuals.indicator = 0 if car.visuals.indicator == 1 else 1
		KEY_R:
			car.visuals.indicator = 0 if car.visuals.indicator == -1 else -1
		KEY_X:
			car.visuals.hazards = not car.visuals.hazards
		KEY_F:
			if car.is_stopped():
				car.toggle_door("FL", not car.visuals.is_door_open("FL"))
		KEY_P:
			if car.is_stopped() and car.paint_index >= 0:
				car.paint_index = (car.paint_index + 1) % StreetCarVisuals.COLORS.size()
				car.visuals.set_paint(car.paint_index)
				_show_notice(StreetCarVisuals.COLOR_NAMES[car.paint_index])


func _physics_process(delta: float) -> void:
	if not is_instance_valid(occupant):
		return
	occupant.global_position = car.visuals.seat.global_position
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if captured and not _transitioning:
		var drive := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
		var steer := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
		car.set_drive(drive, steer, Input.is_action_pressed("jump"))
	else:
		car.set_drive(0.0, 0.0, true)
	if not _transitioning and _avatar is PlayerAvatarVisual:
		var visual := _avatar as PlayerAvatarVisual
		if visual.uses_authored_seat_motion():
			_avatar_pose.driving_clip = visual.update_driving_pose(car.forward_speed(), car.steering, delta)
	driving_camera.follow(car, delta)
	_notice_time = maxf(0.0, _notice_time - delta)
	var status := "%d km/h   •   Engine %d%%   •   WASD Drive   •   Space Brake   •   C View   •   E Exit" % [
		roundi(absf(car.forward_speed()) * 3.6), roundi(car.damage.health)]
	var secondary := "H Horn   ·   L Lights   ·   Q/R Signals   ·   X Hazards   ·   F Door"
	if car.paint_index >= 0:
		secondary += "   ·   P Paint"
	if _notice_time > 0.0:
		secondary = _notice
	_readout.text = status + "\n" + secondary
	_hud.visible = captured


func _find_exit(doors: Array[String] = ["FL", "FR"]) -> Vector3:
	var space := car.get_world_3d().direct_space_state
	var capsule := occupant.standing_capsule_for_exit() as CapsuleShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = occupant.collision_mask | HumanoidRagdoll.CORPSE_LAYER
	query.margin = 0.04
	query.exclude = [occupant.get_rid()]
	var floor_exclusions: Array[RID] = [car.get_rid(), occupant.get_rid()]
	for door: String in doors:
		if not car.door_has_clearance(door):
			continue
		var marker := car.visuals.model.get_node("Exit_" + door) as Node3D
		var outward := car.global_basis.x.slide(Vector3.UP).normalized() * (1.0 if door == "FL" else -1.0)
		for distance: float in [0.35, 0.60, 0.85]:
			var point := marker.global_position + outward * distance
			var floor_height := _supported_floor(space, point, capsule.radius * 0.82, floor_exclusions)
			if not is_finite(floor_height):
				continue
			var feet := Vector3(point.x, floor_height + EXIT_FOOT_CLEARANCE, point.z)
			query.transform.origin = feet + Vector3.UP * (capsule.height * 0.5)
			if not _crosses_player_boundary(occupant, car.visuals.seat.global_position, query.transform.origin) \
					and space.intersect_shape(query, 1).is_empty():
				return feet
	return Vector3.INF


func _crosses_player_boundary(actor: CharacterBody3D, from: Vector3, to: Vector3) -> bool:
	var mask := actor.collision_mask & PLAYER_BOUNDARY_MASK
	if mask == 0:
		return false
	var ray := PhysicsRayQueryParameters3D.create(from, to, mask)
	return not car.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _supported_floor(space: PhysicsDirectSpaceState3D, point: Vector3, foot_radius: float,
		exclusions: Array[RID]) -> float:
	var lowest := INF
	var highest := -INF
	# The full footprint has to fit across road seams and curb edges.
	for offset: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var sample := point + offset * foot_radius
		var cast := PhysicsRayQueryParameters3D.create(
			sample + Vector3.UP * 1.0, sample - Vector3.UP * 0.65, 1, exclusions)
		var ground := space.intersect_ray(cast)
		if ground.is_empty() or not ground.collider is StaticBody3D or ground.normal.dot(Vector3.UP) < 0.65:
			return INF
		lowest = minf(lowest, ground.position.y)
		highest = maxf(highest, ground.position.y)
	return highest if highest - lowest <= EXIT_MAX_FLOOR_STEP else INF


func _show_notice(message: String) -> void:
	_notice = message
	_notice_time = 2.4
