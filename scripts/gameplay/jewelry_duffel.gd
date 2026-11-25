class_name JewelryDuffel
extends CarryableLoot

const RELEASE_DISTANCE := 0.85
const RELEASE_MARGIN := 0.025

var ring_count: int
var _worn := false
var _cargo_mount: Node3D
var _ground_layer: int
var _ground_mask: int


func _ready() -> void:
	if ring_count > 0:
		display_name = "Jewelry Bag (%d rings)" % ring_count
	_ground_layer = collision_layer
	_ground_mask = collision_mask
	process_physics_priority = 10
	super._ready()
	_sweep_radius = _collision.shape.get_debug_mesh().get_aabb().size.length() * 0.5


func try_pick_up(actor: CharacterBody3D, view: Camera3D, _hand_anchor: Node3D) -> bool:
	if not is_instance_valid(actor):
		return false
	var back_mount := actor.get_node_or_null("DuffelBackMount") as Marker3D
	if not super.try_pick_up(actor, view, back_mount):
		return false
	_worn = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = true
	global_transform = back_mount.global_transform
	reset_physics_interpolation()
	return true


func _physics_process(delta: float) -> void:
	if is_instance_valid(_cargo_mount):
		global_transform = _cargo_mount.global_transform
		return
	if not _worn:
		super._physics_process(delta)
		return
	if not is_instance_valid(_holder) or not is_instance_valid(_anchor) or not _holder.is_inside_tree():
		reset_to_spawn()
		return
	global_transform = _anchor.global_transform


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _worn or not _has_authority():
		return
	# Sweep fast throws, then let the contact solver roll and settle the hull.
	if state.linear_velocity.length_squared() > 4.0:
		_limit_step_motion(state)
	super._integrate_forces(state)


func release(actor: CharacterBody3D, throw_direction: Vector3 = Vector3.ZERO) -> bool:
	if not _has_authority() or not is_held_by(actor):
		return false
	var placement := _release_position(actor, throw_direction)
	if not placement.is_finite():
		return false
	global_transform = Transform3D(actor.global_basis, placement)
	reset_physics_interpolation()
	_restore_physics()
	return super.release(actor, throw_direction)


func reset_to_spawn() -> void:
	if (_worn or is_instance_valid(_cargo_mount)) and _has_authority():
		_cargo_mount = null
		_restore_physics()
	super.reset_to_spawn()


func stow_in(actor: CharacterBody3D, mount: Node3D) -> bool:
	if not _has_authority() or not _worn or not is_held_by(actor):
		return false
	_stop_carry()
	_worn = false
	_cargo_mount = mount
	global_transform = mount.global_transform
	reset_physics_interpolation()
	show()
	return true


func take_from_cargo(actor: CharacterBody3D, mount: Node3D) -> bool:
	if not _has_authority() or _cargo_mount != mount:
		return false
	var back_mount := actor.get_node_or_null("DuffelBackMount") as Marker3D
	if back_mount == null:
		return false
	_cargo_mount = null
	_worn = true
	_holder = actor
	_anchor = back_mount
	gravity_scale = 0.0
	global_transform = back_mount.global_transform
	reset_physics_interpolation()
	return true


func _restore_physics() -> void:
	_worn = false
	collision_layer = _ground_layer
	collision_mask = _ground_mask
	freeze = false


func _release_position(actor: CharacterBody3D, throw_direction: Vector3) -> Vector3:
	var horizontal_throw := Vector3(throw_direction.x, 0.0, throw_direction.z)
	var actor_basis := actor.global_basis
	var directions: Array[Vector3] = [actor_basis.z, actor_basis.x, -actor_basis.x, -actor_basis.z]
	if not throw_direction.is_zero_approx():
		directions = [horizontal_throw.normalized() if horizontal_throw.length_squared() > 0.001 else -actor_basis.z]
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _collision.shape
	query.collision_mask = _ground_mask
	query.exclude = [get_rid(), actor.get_rid()]
	query.margin = RELEASE_MARGIN
	var torso := Vector3(actor.global_position.x, _anchor.global_position.y, actor.global_position.z)
	var player_gap := PhysicsShapeQueryParameters3D.new()
	player_gap.shape = query.shape
	player_gap.collision_mask = actor.collision_layer
	player_gap.exclude = [get_rid()]
	player_gap.margin = RELEASE_MARGIN
	for direction: Vector3 in directions:
		query.transform = Transform3D(actor_basis, torso)
		query.motion = direction * RELEASE_DISTANCE
		var travel := space.cast_motion(query)
		if travel.size() != 2:
			continue
		var release_point := torso + query.motion * maxf(0.0, travel[0] - 0.035)
		query.transform.origin = release_point
		query.motion = Vector3.ZERO
		player_gap.transform = query.transform
		if space.intersect_shape(query, 1).is_empty() and space.intersect_shape(player_gap, 1).is_empty():
			return release_point
	return Vector3.INF
