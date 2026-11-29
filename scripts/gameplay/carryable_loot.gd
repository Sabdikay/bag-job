class_name CarryableLoot
extends RigidBody3D
## Host-owned physical valuable. Transport and scoring are separate systems.

const PHYSICS_LAYER: int = 1 << 2

@export var display_name: String = "Diamond"
@export var pickup_distance: float = 3.0
@export var throw_speed: float = 7.0
@export var throwable: bool = true
@export var follow_speed: float = 16.0
@export var follow_acceleration: float = 60.0
@export var follow_max_speed: float = 12.0
@export var break_distance: float = 2.5
@export var recovery_anchor: Node3D
@export var stabilize_contacts: bool = false
@export var carry_forward: float = 0.48
@export var carry_down: float = 0.46

@onready var _collision: CollisionShape3D = $Collision
@onready var right_hand_grip := get_node_or_null("RightHandGrip") as Marker3D
@onready var left_hand_grip := get_node_or_null("LeftHandGrip") as Marker3D

var _holder: CharacterBody3D
var _anchor: Node3D
var _ignored_bodies: Array[CharacterBody3D] = []
var _spawn_transform: Transform3D
var _normal_gravity: float
var _reset_requested: bool = false
var _frozen_for_replication: bool = false
var _sweep_radius: float = 0.5
var _shape_half_extents: Vector3
var _rest_time: float = 0.0
var _contact_exceptions: Array[WeakRef] = []


func set_contact_exception(body: PhysicsBody3D, enabled: bool) -> void:
	for index: int in range(_contact_exceptions.size() - 1, -1, -1):
		var existing := _contact_exceptions[index].get_ref() as PhysicsBody3D
		if existing == null or existing == body:
			_contact_exceptions.remove_at(index)
	if enabled:
		_contact_exceptions.append(weakref(body))
		add_collision_exception_with(body)
	else:
		remove_collision_exception_with(body)


func _contact_exclusion_rids() -> Array[RID]:
	var ignored: Array[RID] = [get_rid()]
	for body: CharacterBody3D in _ignored_bodies:
		if is_instance_valid(body):
			ignored.append(body.get_rid())
	# Queries need explicit exclusions; they do not inherit solver exceptions.
	# Weak references avoid looking up stale server body IDs after a disconnect.
	for reference: WeakRef in _contact_exceptions:
		var body := reference.get_ref() as PhysicsBody3D
		if is_instance_valid(body):
			ignored.append(body.get_rid())
	return ignored


func _ready() -> void:
	if is_instance_valid(recovery_anchor):
		global_transform = recovery_anchor.global_transform
	_spawn_transform = global_transform
	_normal_gravity = gravity_scale
	if stabilize_contacts:
		max_contacts_reported = 8
		_shape_half_extents = _collision.shape.get_debug_mesh().get_aabb().size * 0.5
		_sweep_radius = _shape_half_extents.length()
	# The session can switch from offline to a guest after this node is ready.
	if not _has_authority() and not freeze:
		freeze = true
		_frozen_for_replication = true


func _physics_process(_delta: float) -> void:
	if not _has_authority():
		if not freeze:
			freeze = true
			_frozen_for_replication = true
		return
	if _frozen_for_replication:
		freeze = false
		_frozen_for_replication = false
	if is_instance_valid(_holder):
		if not is_instance_valid(_anchor) or not _holder.is_inside_tree():
			_stop_carry()
		elif global_position.distance_to(_carry_goal()) > break_distance:
			_stop_carry()
	elif _anchor != null:
		_stop_carry()
	_restore_cleared_collisions()
	if global_position.y < -5.0:
		reset_to_spawn()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not _has_authority():
		return
	if stabilize_contacts:
		_resolve_world_overlap(state)
	if _reset_requested:
		state.transform = recovery_anchor.global_transform if is_instance_valid(recovery_anchor) else _spawn_transform
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		_reset_requested = false
	elif is_instance_valid(_holder) and is_instance_valid(_anchor):
		_drive_carry(state)
	if stabilize_contacts:
		_limit_step_motion(state)
		_settle_resting_body(state)


func _drive_carry(state: PhysicsDirectBodyState3D) -> void:
	var two_handed := has_hand_grips()
	var hold_position: Vector3 = _safe_hold_position(state) if stabilize_contacts or two_handed else _carry_goal()
	var offset: Vector3 = hold_position - state.transform.origin
	var desired_velocity: Vector3 = (offset * follow_speed + _holder.velocity).limit_length(follow_max_speed)
	desired_velocity = _slide_carry_contacts(state, desired_velocity)
	state.linear_velocity = state.linear_velocity.move_toward(
		desired_velocity, follow_acceleration * state.step
	)
	var target_spin := Vector3.ZERO
	if two_handed:
		var desired := _carry_orientation().orthonormalized().get_rotation_quaternion()
		var rotation_error := (desired * state.transform.basis.orthonormalized().get_rotation_quaternion().inverse()).normalized()
		if rotation_error.w < 0.0:
			rotation_error = -rotation_error
		var angle := rotation_error.get_angle()
		if angle > 0.001:
			target_spin = rotation_error.get_axis() * minf(angle * 13.0, 10.0)
	state.angular_velocity = state.angular_velocity.move_toward(target_spin, (45.0 if two_handed else 20.0) * state.step)


func _slide_carry_contacts(state: PhysicsDirectBodyState3D, motion: Vector3) -> Vector3:
	for contact: int in range(state.get_contact_count()):
		var normal: Vector3 = (state.transform.basis * state.get_contact_local_normal(contact)).normalized()
		var inward_speed: float = motion.dot(normal)
		if inward_speed < 0.0:
			motion -= normal * inward_speed
	return motion


func _settle_resting_body(state: PhysicsDirectBodyState3D) -> void:
	if is_instance_valid(_holder) or state.linear_velocity.length() > 0.45 or state.angular_velocity.length() > 1.5:
		_rest_time = 0.0
		return
	var shape_transform := state.transform * _collision.transform
	var shape_basis := shape_transform.basis
	var support: float = absf(shape_basis.x.y) * _shape_half_extents.x + absf(shape_basis.y.y) * _shape_half_extents.y + absf(shape_basis.z.y) * _shape_half_extents.z
	var origin := shape_transform.origin
	var query := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * (support + 0.015), collision_mask, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
		_rest_time = 0.0
		return
	_rest_time += state.step
	if _rest_time >= 0.3:
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		state.sleeping = true


func _resolve_world_overlap(state: PhysicsDirectBodyState3D) -> void:
	# Recover small rotational/impact penetrations in the physics callback.
	# A sweep alone cannot resolve a shape that already starts inside a surface.
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _collision.shape
	query.transform = state.transform * _collision.transform
	query.margin = 0.001
	query.collision_mask = collision_mask
	query.exclude = _contact_exclusion_rids()
	var points: PackedVector3Array = get_world_3d().direct_space_state.collide_shape(query, 4)
	var separation := Vector3.ZERO
	for index: int in range(0, points.size() - 1, 2):
		var candidate: Vector3 = points[index + 1] - points[index]
		if candidate.length_squared() > separation.length_squared():
			separation = candidate
	var depth: float = separation.length()
	if depth > 0.003 and depth < 0.5:
		var normal: Vector3 = separation / depth
		state.transform.origin += separation + normal * 0.002
		if state.linear_velocity.dot(normal) < 0.0:
			state.linear_velocity = state.linear_velocity.slide(normal)
		state.angular_velocity *= 0.65
		if normal.y > 0.7 and not is_instance_valid(_holder):
			# Correcting penetration bypasses that frame's solver friction. Apply
			# bounded ground friction here so a recovered bag does not keep skating.
			state.linear_velocity = state.linear_velocity.move_toward(Vector3.ZERO, 8.0 * state.step)
			if state.linear_velocity.length() < 0.06 and state.angular_velocity.length() < 0.06:
				state.linear_velocity = Vector3.ZERO
				state.angular_velocity = Vector3.ZERO
				state.sleeping = true


func _limit_step_motion(state: PhysicsDirectBodyState3D) -> void:
	# CCD alone can still allow a rotating bag to penetrate before its solver
	# catches up. Conservatively sweep this tick, with room for rotating corners.
	if state.linear_velocity.length_squared() < 1.0:
		return
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _collision.shape
	query.transform = state.transform * _collision.transform
	query.motion = state.linear_velocity * state.step
	query.margin = 0.005 + minf(0.08, state.angular_velocity.length() * state.step * _sweep_radius)
	query.collision_mask = collision_mask
	query.exclude = _contact_exclusion_rids()
	var travel: PackedFloat32Array = get_world_3d().direct_space_state.cast_motion(query)
	if travel.size() == 2 and travel[0] < 1.0:
		state.linear_velocity *= maxf(0.0, travel[0] - 0.01)


func _safe_hold_position(state: PhysicsDirectBodyState3D) -> Vector3:
	# The camera anchor can be below the floor at extreme pitch while crouching.
	# Sweep the complete collision shape, not a ray, before selecting its target.
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _collision.shape
	query.transform = state.transform * _collision.transform
	query.motion = _carry_goal() - state.transform.origin
	query.margin = 0.005
	query.collision_mask = collision_mask
	query.exclude = [get_rid(), _holder.get_rid()]
	var travel: PackedFloat32Array = get_world_3d().direct_space_state.cast_motion(query)
	var fraction: float = travel[0] if travel.size() == 2 else 0.0
	return state.transform.origin + query.motion * fraction


func has_hand_grips() -> bool:
	return right_hand_grip != null and left_hand_grip != null


func ensure_hand_grips() -> bool:
	if has_hand_grips():
		return true
	if _collision == null or _collision.shape == null:
		return false
	# New handheld props get a rear-side support grip from their collider.
	# Authored markers override the generated pose for unusual silhouettes.
	var bounds := _collision.transform * _collision.shape.get_debug_mesh().get_aabb()
	var center := bounds.get_center()
	var spread := clampf(bounds.size.x * 0.47, 0.065, 0.30)
	var height := bounds.position.y + bounds.size.y * 0.24
	var rear := bounds.end.z + 0.02
	if right_hand_grip == null:
		right_hand_grip = _make_hand_grip(Vector3(center.x + spread, height, rear))
	if left_hand_grip == null:
		left_hand_grip = _make_hand_grip(Vector3(center.x - spread, height, rear))
	return true


func _make_hand_grip(offset: Vector3) -> Marker3D:
	var grip := Marker3D.new()
	grip.position = offset
	add_child(grip)
	return grip


func _carry_orientation() -> Basis:
	if not is_instance_valid(_holder):
		return global_basis
	var forward := -_holder.global_basis.z.slide(Vector3.UP).normalized()
	return Basis.looking_at(forward)


func _carry_goal() -> Vector3:
	if not has_hand_grips():
		return _anchor.global_position
	var view := _anchor.get_parent() as Camera3D
	if view == null:
		return _anchor.global_position
	# Carry at shoulder reach. Only a small height adjustment follows gaze.
	var goal := _holder.global_position - _carry_orientation().z * carry_forward
	goal.y = view.global_position.y - carry_down - view.global_basis.z.y * 0.08
	return goal


func _pickup_point() -> Vector3:
	return global_position


func can_pick_up(actor: CharacterBody3D, view: Camera3D) -> bool:
	if not _has_authority() or _is_pickup_locked() or _reset_requested or is_instance_valid(_holder):
		return false
	if not is_instance_valid(actor) or not is_instance_valid(view):
		return false
	if not actor.is_ancestor_of(view) or not actor.is_inside_tree():
		return false
	var point := _pickup_point()
	if view.global_position.distance_to(point) > pickup_distance:
		return false
	var query := PhysicsRayQueryParameters3D.create(
		view.global_position, point, collision_mask | collision_layer, [actor.get_rid()]
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") == self


func _is_pickup_locked() -> bool:
	return freeze


func try_pick_up(actor: CharacterBody3D, view: Camera3D, anchor: Node3D) -> bool:
	if not is_instance_valid(actor) or not is_instance_valid(anchor):
		return false
	if not actor.is_ancestor_of(anchor):
		return false
	if not can_pick_up(actor, view):
		return false
	_holder = actor
	_anchor = anchor
	if actor not in _ignored_bodies:
		_ignored_bodies.append(actor)
		add_collision_exception_with(actor)
	gravity_scale = 0.0
	can_sleep = false
	sleeping = false
	return true


func is_held_by(actor: CharacterBody3D) -> bool:
	return is_instance_valid(_holder) and _holder == actor


func apply_blast_push(impulse: Vector3) -> void:
	if _has_authority() and not freeze and not _reset_requested and not is_instance_valid(_holder):
		sleeping = false
		apply_central_impulse(impulse)


func release(actor: CharacterBody3D, throw_direction: Vector3 = Vector3.ZERO) -> bool:
	if not _has_authority() or not is_held_by(actor):
		return false
	linear_velocity = actor.velocity.limit_length(8.0)
	if throwable and not throw_direction.is_zero_approx():
		linear_velocity += throw_direction.normalized() * throw_speed + Vector3.UP
		angular_velocity = Vector3(3.0, 5.0, 2.0)
	_stop_carry()
	return true


func reset_to_spawn() -> void:
	if not _has_authority():
		return
	_stop_carry()
	_reset_requested = true
	sleeping = false


func _stop_carry() -> void:
	_holder = null
	_anchor = null
	gravity_scale = _normal_gravity
	can_sleep = true
	sleeping = false


func _restore_cleared_collisions() -> void:
	if _ignored_bodies.is_empty():
		return
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	var overlaps: Array[Dictionary] = []
	for child: Node in get_children():
		var shape := child as CollisionShape3D
		if shape == null or shape.disabled or shape.shape == null:
			continue
		query.shape = shape.shape
		query.transform = shape.global_transform
		overlaps.append_array(get_world_3d().direct_space_state.intersect_shape(query, 32))
	for index: int in range(_ignored_bodies.size() - 1, -1, -1):
		var body: CharacterBody3D = _ignored_bodies[index]
		if not is_instance_valid(body):
			_ignored_bodies.remove_at(index)
			continue
		if body == _holder:
			continue
		var overlapping: bool = false
		for hit: Dictionary in overlaps:
			if hit.get("collider") == body:
				overlapping = true
				break
		if not overlapping:
			remove_collision_exception_with(body)
			_ignored_bodies.remove_at(index)


func _has_authority() -> bool:
	return multiplayer.is_server() and is_multiplayer_authority()
