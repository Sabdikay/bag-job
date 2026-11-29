class_name PhysicalFurniture
extends CarryableLoot
## A two-handed grip on a rigid body. Motion is driven at physics time.

enum Mode { IDLE, LIFT, CARRY, DRAG, RELEASE, THROW }

const GRIP_DISTANCE := 0.47
const MAX_GRIP_DISTANCE := 0.76
const DEFAULT_STRENGTH := 36.0
const UP_ANGLE_SPEED := 3.0
const MIN_ACTOR_CLEARANCE := 0.37

@export var can_be_lifted: bool = true
@export var can_be_dragged: bool = true
@export var keep_upright: bool = false
@export var fitted_collision: bool = false
## Each marker group faces outward along +Z and contains LeftGrip and RightGrip.
@export var grip_points: Array[Node3D] = []
@export_range(0.2, 4.0, 0.05) var movement_resistance: float = 1.0
@export_range(0.0, 100.0, 0.5) var grip_strength_required: float = 8.0

var hold_mode: Mode = Mode.IDLE
var active_grip: int = -1
var _heading: Vector3 = Vector3.FORWARD
var _load: float
var _box_bounds: AABB


func _ready() -> void:
	axis_lock_angular_x = keep_upright
	axis_lock_angular_z = keep_upright
	# Compound furniture relies on solver contacts. The bag stabilizer sweeps
	# only the primary shape and can put a tilted body to sleep on one edge.
	stabilize_contacts = not fitted_collision
	continuous_cd = true
	break_distance = 1.25
	max_contacts_reported = 8
	linear_damp = 1.8
	angular_damp = 4.0
	var shape := get_node("Collision") as CollisionShape3D
	var bounds := shape.transform * shape.shape.get_debug_mesh().get_aabb()
	if fitted_collision:
		for child: Node in get_children():
			if child is CollisionShape3D and child != shape:
				bounds = bounds.merge(child.transform * child.shape.get_debug_mesh().get_aabb())
	_set_grip_bounds(bounds)
	super._ready()


func _set_grip_bounds(bounds: AABB) -> void:
	_box_bounds = bounds
	if grip_points.is_empty():
		for outward: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT]:
			_add_box_grip(outward)


func _add_box_grip(outward: Vector3) -> void:
	var grip := Marker3D.new()
	var center := _box_bounds.get_center()
	center.y = _box_bounds.end.y
	grip.position = center + outward * (_box_bounds.size * 0.5)
	grip.basis = Basis.looking_at(-outward)
	add_child(grip)
	var half_width := absf(grip.basis.x.dot(_box_bounds.size)) * 0.5
	var hand_spacing := minf(0.24, half_width * 0.75)
	for side: int in [-1, 1]:
		var hand := Marker3D.new()
		hand.name = "LeftGrip" if side < 0 else "RightGrip"
		# The grip root sits on the edge. The child markers are wrist anchors.
		hand.position = Vector3(side * hand_spacing, 0.026, 0.064)
		grip.add_child(hand)
	grip_points.append(grip)


func _pickup_point() -> Vector3:
	return _collision.global_position


func grip_for(actor: CharacterBody3D) -> int:
	var torso := actor.global_position + Vector3.UP
	var best: int = -1
	var nearest: float = INF
	for index: int in grip_points.size():
		var grip := grip_points[index]
		if not is_instance_valid(grip) or not grip.has_node("LeftGrip") or not grip.has_node("RightGrip"):
			continue
		var to_actor := torso - grip.global_position
		if grip.global_basis.z.dot(to_actor) <= 0.0 or to_actor.length() > 1.25:
			continue
		if to_actor.length_squared() < nearest:
			nearest = to_actor.length_squared()
			best = index
	return best


func get_mode_for(actor: CharacterBody3D) -> Mode:
	var strength := _strength(actor)
	if grip_strength_required > strength:
		return Mode.IDLE
	if can_be_lifted and mass <= strength * 0.48 and _box_bounds.size.length() <= 1.55:
		return Mode.LIFT
	return Mode.DRAG if can_be_dragged else Mode.IDLE


func _strength(actor: CharacterBody3D) -> float:
	if actor.has_method("get_furniture_grip_strength"):
		return maxf(1.0, float(actor.call("get_furniture_grip_strength")))
	return DEFAULT_STRENGTH


func can_pick_up(actor: CharacterBody3D, view: Camera3D) -> bool:
	return super.can_pick_up(actor, view) and get_mode_for(actor) != Mode.IDLE and grip_for(actor) >= 0


func try_pick_up(actor: CharacterBody3D, view: Camera3D, anchor: Node3D) -> bool:
	if not super.try_pick_up(actor, view, anchor):
		return false
	active_grip = grip_for(actor)
	hold_mode = get_mode_for(actor)
	_heading = grip_center() - actor.global_position
	_heading.y = 0.0
	_heading = _heading.normalized()
	_load = mass / _strength(actor) * movement_resistance
	if hold_mode == Mode.DRAG:
		gravity_scale = _normal_gravity
	return true


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not _has_authority():
		return
	if active_grip >= 0 and not is_instance_valid(_holder):
		active_grip = -1
		hold_mode = Mode.RELEASE
	elif active_grip >= 0:
		var horizontal := grip_center() - _holder.global_position
		horizontal.y = 0.0
		if horizontal.length() > 1.25 or absf(grip_center().y - _holder.global_position.y - 1.05) > 1.0:
			release(_holder)
		else:
			if hold_mode == Mode.LIFT and absf(_carry_goal().y - global_position.y) < 0.12:
				hold_mode = Mode.CARRY
			if horizontal.length() > 0.25:
				_heading = _heading.lerp(horizontal.normalized(), minf(delta * 1.8, 1.0)).normalized()
	elif sleeping:
		hold_mode = Mode.IDLE


func _carry_goal() -> Vector3:
	var contact := _holder.global_position + _heading * GRIP_DISTANCE
	var goal := global_position + contact - grip_center()
	goal.y = global_position.y
	if hold_mode != Mode.DRAG:
		var view := _anchor.get_parent() as Camera3D
		var pitch := (-view.global_basis.z).y
		goal.y = _holder.global_position.y + lerpf(0.24, 1.00, clampf(0.55 + pitch * 0.72, 0.0, 1.0))
	return goal


func _drive_carry(state: PhysicsDirectBodyState3D) -> void:
	var dragging := hold_mode == Mode.DRAG
	var grip := grip_points[active_grip]
	var goal := _carry_goal()
	var offset := goal - state.transform.origin
	var body_velocity := _holder.velocity * 0.42
	if dragging:
		offset.y = 0.0
		body_velocity.y = 0.0
	var desired := (offset * 6.5 + body_velocity).limit_length(_speed_limit() * 1.35)
	desired = _slide_carry_contacts(state, desired)
	var correction := (desired - state.linear_velocity) * 14.0
	if dragging:
		correction.y = 0.0
		if desired.length() > 0.04:
			var friction_assist := state.total_gravity.length() * 0.62
			correction += desired.normalized() * friction_assist
	state.apply_central_force(correction.limit_length(34.0 / (1.0 + _load * 0.40)) * mass)

	var outward := _holder.global_position - grip.global_position
	outward.y = 0.0
	var face := grip.global_basis.z
	face.y = 0.0
	var turn := face.signed_angle_to(outward, Vector3.UP)
	var angular_goal := Vector3.UP * clampf(turn * 3.8, -1.7, 1.7)
	var upright := state.transform.basis.y.cross(Vector3.UP)
	angular_goal += upright * (UP_ANGLE_SPEED if not dragging else 6.0)
	state.angular_velocity = state.angular_velocity.move_toward(angular_goal, state.step * 8.0)


func _speed_limit() -> float:
	if hold_mode == Mode.DRAG:
		return clampf(2.2 / (1.0 + _load * 0.42), 0.58, 1.85)
	return clampf(3.4 / (1.0 + _load * 0.65), 1.65, 3.1)


func limit_actor_motion(actor: CharacterBody3D, motion: Vector3, delta: float) -> Vector3:
	var horizontal := Vector3(motion.x, 0.0, motion.z).limit_length(_speed_limit())
	var offset := grip_center() - actor.global_position
	offset.y = 0.0
	var distance := offset.length()
	var toward := offset.normalized()
	var radial := horizontal.dot(toward)
	var vertical := grip_center().y - actor.global_position.y - 1.05
	var reach := clampf(sqrt(maxf(0.0, MAX_GRIP_DISTANCE ** 2 - vertical ** 2)), 0.49, MAX_GRIP_DISTANCE)
	var minimum_speed := minf((distance - reach) / delta, 0.0)
	var maximum_speed := maxf((distance - MIN_ACTOR_CLEARANCE) / delta, 0.0)
	horizontal += toward * (clampf(radial, minimum_speed, maximum_speed) - radial)
	# Cap a sidestep at the reachable arc even when its radial speed is zero.
	var next_offset := offset - horizontal * delta
	if next_offset.length() > maxf(distance, reach):
		horizontal = (offset - next_offset.limit_length(maxf(distance, reach))) / delta
	return Vector3(horizontal.x, motion.y, horizontal.z)


func grip_center() -> Vector3:
	if active_grip < 0 or active_grip >= grip_points.size():
		return global_position
	return grip_points[active_grip].global_position


func hand_grip(right_hand: bool) -> Node3D:
	if active_grip < 0 or active_grip >= grip_points.size():
		return null
	var path := NodePath("RightGrip") if right_hand else NodePath("LeftGrip")
	return grip_points[active_grip].get_node_or_null(path) as Node3D


func reset_to_spawn() -> void:
	if not _has_authority():
		return
	active_grip = -1
	hold_mode = Mode.IDLE
	super.reset_to_spawn()


func can_throw_held() -> bool:
	return throwable and hold_mode in [Mode.LIFT, Mode.CARRY]


func release(actor: CharacterBody3D, throw_direction: Vector3 = Vector3.ZERO) -> bool:
	var throwing := not throw_direction.is_zero_approx()
	if throwing and not can_throw_held():
		return false
	var carried_velocity := linear_velocity
	if not super.release(actor):
		return false
	hold_mode = Mode.THROW if throwing else Mode.RELEASE
	active_grip = -1
	linear_velocity = carried_velocity.limit_length(3.0)
	if throwing:
		var impulse := throw_direction.normalized() * (throw_speed / (1.0 + _load)) + Vector3.UP * 1.3
		apply_central_impulse(impulse * mass)
		apply_torque_impulse(Vector3(0.25, 0.13, 0.10) * mass)
	return true
