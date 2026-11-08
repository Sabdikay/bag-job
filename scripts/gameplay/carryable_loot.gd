class_name CarryableLoot
extends RigidBody3D
## Host-owned physical valuable. Transport and scoring are separate systems.

const PHYSICS_LAYER: int = 1 << 2

@export var display_name: String = "Diamond"
@export var pickup_distance: float = 3.0
@export var throw_speed: float = 7.0
@export var follow_speed: float = 16.0
@export var follow_acceleration: float = 60.0
@export var break_distance: float = 2.5
@export var recovery_anchor: Node3D

@onready var _collision: CollisionShape3D = $Collision

var _holder: CharacterBody3D
var _anchor: Node3D
var _ignored_bodies: Array[CharacterBody3D] = []
var _spawn_transform: Transform3D
var _normal_gravity: float
var _reset_requested: bool = false
var _frozen_for_replication: bool = false


func _ready() -> void:
	if is_instance_valid(recovery_anchor):
		global_transform = recovery_anchor.global_transform
	_spawn_transform = global_transform
	_normal_gravity = gravity_scale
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
		elif global_position.distance_to(_anchor.global_position) > break_distance:
			_stop_carry()
	elif _anchor != null:
		_stop_carry()
	_restore_cleared_collisions()
	if global_position.y < -5.0:
		reset_to_spawn()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not _has_authority():
		return
	if _reset_requested:
		state.transform = recovery_anchor.global_transform if is_instance_valid(recovery_anchor) else _spawn_transform
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		_reset_requested = false
	elif is_instance_valid(_holder) and is_instance_valid(_anchor):
		# A bounded physical spring keeps collision response active while carried.
		var offset: Vector3 = _anchor.global_position - state.transform.origin
		var desired_velocity: Vector3 = (offset * follow_speed + _holder.velocity).limit_length(12.0)
		state.linear_velocity = state.linear_velocity.move_toward(
			desired_velocity, follow_acceleration * state.step
		)
		state.angular_velocity = state.angular_velocity.move_toward(Vector3.ZERO, 20.0 * state.step)


func can_pick_up(actor: CharacterBody3D, view: Camera3D) -> bool:
	if not _has_authority() or freeze or _reset_requested or is_instance_valid(_holder):
		return false
	if not is_instance_valid(actor) or not is_instance_valid(view):
		return false
	if not actor.is_ancestor_of(view) or not actor.is_inside_tree():
		return false
	if view.global_position.distance_to(global_position) > pickup_distance:
		return false
	var query := PhysicsRayQueryParameters3D.create(
		view.global_position, global_position, collision_mask | collision_layer, [actor.get_rid()]
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") == self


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


func release(actor: CharacterBody3D, throw_direction: Vector3 = Vector3.ZERO) -> bool:
	if not _has_authority() or not is_held_by(actor):
		return false
	linear_velocity = actor.velocity.limit_length(8.0)
	if not throw_direction.is_zero_approx():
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
	query.shape = _collision.shape
	query.transform = _collision.global_transform
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	var overlaps: Array[Dictionary] = get_world_3d().direct_space_state.intersect_shape(query, 32)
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
