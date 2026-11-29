class_name StreetCar
extends VehicleBody3D
## Drivable compact sedan. The imported model faces local +Z.

const VEHICLE_GROUP := &"street_vehicles"
const WHEELBASE := 2.8
const MAX_STEERING := deg_to_rad(38.0)
const FORWARD_LIMIT := 14.0
const REVERSE_LIMIT := 4.5
const BRAKE_FORCE := 85.0
const EXIT_CLEARANCE_TIME := 0.45
const SEAT_NODES: Array[NodePath] = [^"Seat_Driver", ^"Seat_Passenger", ^"Seat_RearL", ^"Seat_RearR"]

signal claimed_by_player

@export var player_accessible := true
@export var paint_index := 0
@export var registration := "AU 100"
@export var driving_bounds: Rect2
@export var wheelbase := WHEELBASE

@onready var visuals: StreetCarVisuals = $Visuals
@onready var audio: StreetCarAudio = $Audio

var driver: Node3D
var damage: StreetCarDamage
var cargo: StreetCarCargo
var player_claimed := false
var boarding_crew := 0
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
var _incoming_velocity := Vector3.ZERO
var _contacts: Dictionary[int, bool] = {}
var _exiting_actor_id := 0
var _exit_clearance := 0.0


func _ready() -> void:
	add_to_group(VEHICLE_GROUP)
	_home = global_transform
	can_sleep = false
	visuals.set_paint(paint_index)
	visuals.set_registration(registration)
	visuals.door_closed.connect(audio.play_latch)
	max_contacts_reported = 8
	damage = StreetCarDamage.new()
	damage.name = "Damage"
	add_child(damage)
	damage.setup(self)
	cargo = StreetCarCargo.new()
	cargo.name = "Cargo"
	add_child(cargo)
	cargo.setup(visuals)
	if not player_accessible:
		for child: Node in get_children():
			if child is Area3D:
				child.collision_layer = 0
	for suffix: String in StreetCarVisuals.DOORS:
		var mesh := visuals.model.get_node("Wheel_" + suffix) as MeshInstance3D
		var wheel := VehicleWheel3D.new()
		wheel.name = "Suspension_" + suffix
		wheel.position = mesh.position + Vector3(0, 0.10, 0)
		wheel.wheel_radius = mesh.get_aabb().size.y * 0.5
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


func blocks_standing_recovery(feet: Vector3, radius: float) -> bool:
	if absf(feet.y - global_position.y) > 2.5:
		return false
	var hull := $LowerBody as CollisionShape3D
	var half := (hull.shape as BoxShape3D).size * 0.5 + Vector3.ONE * (radius + 0.15)
	var local := hull.to_local(feet)
	var ahead := hull.global_basis.inverse() * linear_velocity * 0.18
	var footprint := AABB(Vector3(-half.x, -1.0, -half.z), Vector3(2.0 * half.x, 2.0, 2.0 * half.z))
	var point := Vector3(local.x, 0.0, local.z)
	return footprint.has_point(point) or footprint.intersects_segment(point, point - ahead.slide(Vector3.UP))


func has_seated_crew() -> bool:
	if boarding_crew > 0:
		return true
	for seat: NodePath in SEAT_NODES:
		for child: Node in visuals.model.get_node(seat).get_children():
			if child is CharacterBody3D:
				return true
	return false


func apply_wreck_blast_to_crew() -> void:
	for seat: NodePath in SEAT_NODES:
		for occupant: Node in visuals.model.get_node(seat).get_children():
			if occupant.has_method("apply_fatal_blast"):
				occupant.apply_fatal_blast()


func set_drive(direction: float, steer_input: float, hard_brake: bool = false) -> void:
	_target_direction = clampf(direction, -1.0, 1.0)
	_steer_request = clampf(steer_input, -1.0, 1.0)
	_hard_brake = hard_brake


func start_engine() -> void:
	if powered or damage.health <= 0.0:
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


func protect_exit(actor: CharacterBody3D) -> void:
	_exiting_actor_id = actor.get_instance_id()
	_exit_clearance = EXIT_CLEARANCE_TIME


func claim_for_player() -> void:
	if not player_claimed:
		player_claimed = true
		claimed_by_player.emit()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	var contacts: Dictionary[int, bool] = {}
	var velocity_before_contact := _incoming_velocity.slide(Vector3.UP)
	for index: int in state.get_contact_count():
		var collider := state.get_contact_collider_object(index) as Node3D
		if collider == null:
			continue
		# The physics server reports this normal in world axes.
		var normal := state.get_contact_local_normal(index).normalized()
		if absf(normal.y) > 0.65:
			continue
		var id := collider.get_instance_id()
		if contacts.has(id) or _contacts.has(id):
			contacts[id] = true
			continue
		contacts[id] = true
		var target := _impact_actor(collider)
		var approach := -normal.slide(Vector3.UP).normalized()
		if target != null:
			# Character pose changes during exit can register as high collider velocity.
			var closing := velocity_before_contact.dot(approach)
			if closing >= 3.1:
				_hit_actor.call_deferred(target, closing, approach, velocity_before_contact)
		else:
			var other_speed := state.get_contact_collider_velocity_at_position(index).slide(Vector3.UP)
			var closing := (velocity_before_contact - other_speed).dot(approach)
			if closing >= 5.0:
				_crash.call_deferred(closing)
	_contacts = contacts
	_incoming_velocity = state.linear_velocity


func _impact_actor(collider: Node3D) -> Node:
	var target: Node = collider
	while target != null and target != get_tree().current_scene:
		if target.has_method("apply_vehicle_impact"):
			return target
		if target is StreetCar:
			break
		target = target.get_parent()
	return null


func _hit_actor(target: Node, speed: float, approach: Vector3, motion: Vector3) -> void:
	if not is_instance_valid(target) or not is_inside_tree():
		return
	if target == driver or (_exit_clearance > 0.0 and target.get_instance_id() == _exiting_actor_id):
		return
	var direction := (approach + motion.normalized()).normalized()
	var launch := direction * minf((speed - 2.0) * 0.65, 5.4) + Vector3.UP * minf(speed * 0.045, 0.45)
	target.apply_vehicle_impact(clampf((speed - 2.4) * 12.0, 5.0, 160.0), launch, self)
	damage.take_damage(speed * 0.65)


func _crash(speed: float) -> void:
	if not is_inside_tree():
		return
	damage.take_damage(speed * 2.4)
	if is_instance_valid(driver) and driver.has_method("apply_weapon_damage"):
		driver.apply_weapon_damage((speed - 4.0) * 4.0, "crash")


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
	_exit_clearance = maxf(0.0, _exit_clearance - delta)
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
	_fit_tires_to_road()
	visuals.update_motion(steering, braking, reversing, powered, delta)
	audio.update_motion(absf(speed), traction_request, absf(steering), _hard_brake, delta)
	_rollover_time = _rollover_time + delta if global_basis.y.y < 0.31 else 0.0
	if global_position.y < -2.5 or (_rollover_time > 2.0 and not damage.destroyed):
		recover()
	if powered or not is_stopped():
		_idle_time = 0.0
	elif not freeze:
		_idle_time += delta
		if _idle_time > 1.2 and _wheels.all(func(wheel: VehicleWheel3D) -> bool: return wheel.is_in_contact()):
			freeze = true


func _fit_tires_to_road() -> void:
	# Godot's suspension can put the mesh center below its contact radius.
	for wheel: VehicleWheel3D in _wheels:
		var tire := wheel.get_child(0) as MeshInstance3D
		if not wheel.is_in_contact():
			tire.position = Vector3.ZERO
			continue
		var normal := wheel.get_contact_normal()
		var axle := wheel.global_basis.x
		var contact_radius := wheel.wheel_radius * axle.cross(normal).length()
		var clearance := (wheel.global_position - wheel.get_contact_point()).dot(normal)
		tire.global_position = wheel.global_position + normal * clampf(contact_radius - clearance, 0.0, 0.12)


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
	_incoming_velocity = Vector3.ZERO
	_contacts.clear()
	global_transform = _home
	reset_physics_interpolation()
	_rollover_time = 0.0
