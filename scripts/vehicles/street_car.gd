class_name StreetCar
extends VehicleBody3D
## Drivable compact sedan. The imported model faces local +Z.

const VEHICLE_GROUP := &"street_vehicles"
const WHEELBASE := 2.8
const WHEEL_RADIUS := 0.355
const MAX_STEERING := deg_to_rad(38.0)
const FORWARD_LIMIT := 14.0
const REVERSE_LIMIT := 4.5
const BRAKE_FORCE := 85.0

@export var player_accessible := true
@export var paint_index := 0
@export var registration := "AU 100"
@export var driving_bounds: Rect2
@export var wheel_radius := WHEEL_RADIUS
@export var wheelbase := WHEELBASE

@onready var visuals: StreetCarVisuals = $Visuals
@onready var audio: StreetCarAudio = $Audio

var driver: Node3D
var powered := false
var braking := false
var reversing := false
var traction_request := 0.0
var _target_direction := 0.0
var _steer_request := 0.0
var _hard_brake := false
var _player_transition := false
var _home: Transform3D
var _idle_time := 0.0
var _rollover_time := 0.0
var _wheels: Array[VehicleWheel3D] = []


func _ready() -> void:
	add_to_group(VEHICLE_GROUP)
	_home = global_transform
	can_sleep = false
	visuals.set_paint(paint_index)
	visuals.set_registration(registration)
	visuals.door_closed.connect(audio.play_latch)
	if not player_accessible:
		for child: Node in get_children():
			if child is Area3D:
				child.collision_layer = 0
	for suffix: String in StreetCarVisuals.DOORS:
		var mesh := visuals.model.get_node("Wheel_" + suffix) as Node3D
		var wheel := VehicleWheel3D.new()
		wheel.name = "Suspension_" + suffix
		wheel.position = mesh.position + Vector3(0, 0.10, 0)
		wheel.wheel_radius = wheel_radius
		wheel.wheel_rest_length = 0.16
		wheel.suspension_travel = 0.19
		wheel.suspension_stiffness = 42.0
		wheel.suspension_max_force = 9000.0
		wheel.damping_compression = 1.6
		wheel.damping_relaxation = 2.2
		wheel.wheel_roll_influence = 0.08
		wheel.wheel_friction_slip = 3.0
		wheel.use_as_steering = suffix.begins_with("F")
		wheel.use_as_traction = wheel.use_as_steering
		add_child(wheel)
		mesh.reparent(wheel, false)
		mesh.transform = Transform3D.IDENTITY
		_wheels.append(wheel)
	brake = BRAKE_FORCE


func forward_speed() -> float:
	return linear_velocity.dot(global_basis.z)


func is_stopped() -> bool:
	return linear_velocity.length_squared() < 0.49 and angular_velocity.length_squared() < 0.36


func set_drive(direction: float, steer_input: float, hard_brake: bool = false) -> void:
	_target_direction = clampf(direction, -1.0, 1.0)
	_steer_request = clampf(steer_input, -1.0, 1.0)
	_hard_brake = hard_brake


func start_engine() -> void:
	if powered:
		return
	powered = true
	freeze = false
	audio.start_engine(player_accessible)


func stop_engine() -> void:
	powered = false
	set_drive(0.0, 0.0, true)
	audio.stop_engine()
	visuals.indicator = 0
	visuals.hazards = false
	visuals.headlights_on = false


func set_transition(active: bool) -> void:
	_player_transition = active


func toggle_door(door: String, open: bool, actor: CollisionObject3D = null) -> void:
	if open == visuals.is_door_open(door):
		return
	if open and not door_has_clearance(door, actor):
		return
	visuals.move_door(door, open)
	if open:
		audio.play_latch()


func door_has_clearance(door: String, actor: CollisionObject3D = null) -> bool:
	# Test beyond the car's side at knee and elbow height. Skip query-only areas.
	var hinge := visuals.model.get_node("Door_" + door) as Node3D
	var side := 1.0 if door.ends_with("L") else -1.0
	var exclusions: Array[RID] = [get_rid()]
	if is_instance_valid(driver) and driver is CollisionObject3D:
		exclusions.append((driver as CollisionObject3D).get_rid())
	if is_instance_valid(actor):
		exclusions.append(actor.get_rid())
	for height: float in [0.05, 0.47]:
		for depth: float in [0.40, 0.97]:
			var start := hinge.global_position + global_basis * Vector3(side * 0.06, height, -depth)
			var end := start + global_basis.x * side * 1.08
			var cast := PhysicsRayQueryParameters3D.create(start, end, collision_mask, exclusions)
			var hit := get_world_3d().direct_space_state.intersect_ray(cast)
			if not hit.is_empty() and not hit.collider.has_method("begin_vehicle_drive"):
				return false
	return true


func _physics_process(delta: float) -> void:
	var speed := forward_speed()
	var max_steer := MAX_STEERING * lerpf(1.0, 0.46, clampf(absf(speed) / FORWARD_LIMIT, 0.0, 1.0))
	steering = move_toward(steering, _steer_request * max_steer, delta * 2.5)
	var room_to_drive := _has_room_in_bounds()
	var parked := not powered or _player_transition or visuals.doors_in_motion_or_open()
	var stop_for_direction := (speed > 0.5 and _target_direction < 0.0) or (speed < -0.5 and _target_direction > 0.0)
	var speed_limit := FORWARD_LIMIT if _target_direction >= 0.0 else REVERSE_LIMIT
	traction_request = absf(_target_direction) if not parked and not _hard_brake and not stop_for_direction and room_to_drive else 0.0
	reversing = powered and (speed < -0.25 or (traction_request > 0 and _target_direction < 0 and speed < 0.5))
	engine_force = signf(_target_direction) * traction_request * 1850.0 * clampf((speed_limit - absf(speed)) / 2.4, 0.0, 1.0)
	brake = BRAKE_FORCE if parked or _hard_brake or stop_for_direction or not room_to_drive else (6.0 if traction_request == 0.0 else 0.0)
	braking = powered and brake > 20.0
	for index: int in range(2, 4):
		_wheels[index].wheel_friction_slip = 1.15 if _hard_brake and not parked and player_accessible else 3.0
	visuals.update_motion(steering, braking, reversing, powered, delta)
	audio.update_motion(absf(speed), traction_request, absf(steering), _hard_brake, delta)
	_rollover_time = _rollover_time + delta if global_basis.y.y < 0.31 else 0.0
	if global_position.y < -2.5 or _rollover_time > 2.0:
		recover()
	if powered or not is_stopped():
		_idle_time = 0.0
	elif not freeze:
		_idle_time += delta
		if _idle_time > 1.2 and _wheels.all(func(wheel: VehicleWheel3D) -> bool: return wheel.is_in_contact()):
			freeze = true


func _has_room_in_bounds() -> bool:
	if not driving_bounds.has_area():
		return true
	var location := Vector2(global_position.x, global_position.z)
	var nearest := location.clamp(driving_bounds.position, driving_bounds.end)
	var drive_direction := Vector2(global_basis.z.x, global_basis.z.z) * signf(_target_direction)
	return (location - nearest).dot(drive_direction) <= 0.0


func place_on_road(pose: Transform3D) -> void:
	_home = pose
	recover()


func recover() -> void:
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = _home
	reset_physics_interpolation()
	_rollover_time = 0.0
