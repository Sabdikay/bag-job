class_name HumanoidRagdoll
extends Node3D
## Physical bones own the corpse pose. The actor root and session stay stable.

const BONE_SCRIPT = preload("res://scripts/gameplay/corpse_bone.gd")
const CORPSE_LAYER: int = 8
const WORLD_LAYER := 1
const CONTACT_MASK := WORLD_LAYER | CarryableLoot.PHYSICS_LAYER
const MAX_START_CLEARANCE := 0.45
const MAX_SETTLE_TIME := 5.0
var max_settle_time: float = MAX_SETTLE_TIME
var disable_physics_on_park: bool = false
const REST_SAMPLE_INTERVAL := 0.25
const REST_LINEAR_SPEED_SQUARED := 0.16 * 0.16
const REST_ANGULAR_SPEED_SQUARED := 2.5 * 2.5
const RECOVERY_MAX_RISE := 0.55
var _actor: Node3D
var _controller: HumanoidHitboxController
var _skeleton: Skeleton3D
var _head: PhysicalBone3D
var _head_rest_basis := Basis.IDENTITY
var _chest: PhysicalBone3D
var _chest_rest_basis := Basis.IDENTITY
var _simulator: PhysicalBoneSimulator3D
var _bodies: Array[CorpseBone] = []
var _active: bool = false
var _player_exceptions: Array[RID] = []
var _start_exceptions: Array[RID] = []
var _impact_vehicle := RID()
var cabin_vehicle: StreetCar
var _tumble_start_height := 0.0
var _drag_actor: CharacterBody3D
var _drag_body: PhysicalBone3D
var _drag_facing := Vector3.FORWARD
var _drag_clearance := PhysicsShapeQueryParameters3D.new()
var _player_contact_time := 0.0
var _rest_timer := 0.0
var _settle_time := 0.0
var _quiet_samples := 0
var _parked := false
var _snapshot_time: float = 0.0
var _bone_bodies: Dictionary = {}
var _remote_pose: SkeletonModifier3D


func _ready() -> void:
	_actor = get_parent() as Node3D
	var clearance_shape := SphereShape3D.new()
	clearance_shape.radius = 0.14
	_drag_clearance.shape = clearance_shape
	_drag_clearance.collision_mask = WORLD_LAYER
	_controller = _actor.get_node("DamageHitboxes") as HumanoidHitboxController
	_skeleton = _controller.get_skeleton()
	_simulator = PhysicalBoneSimulator3D.new()
	_simulator.name = "CorpseSimulator"
	_skeleton.add_child(_simulator)
	var hitboxes: Array[DamageHitbox] = _controller._hitboxes.duplicate()
	hitboxes.sort_custom(func(a: DamageHitbox, b: DamageHitbox) -> bool: return a.bone_index < b.bone_index)
	for hitbox: DamageHitbox in hitboxes:
		# Keep render-mesh detail on the shot-query path.
		var shape_pose := hitbox.local_transform * hitbox.ragdoll_shape_transform
		var body: CorpseBone = BONE_SCRIPT.new()
		body.name = "Body_" + String(hitbox.bone_name)
		body.set("ragdoll", self)
		body.collision_layer = 0
		body.collision_mask = 0
		body.mass = 4.0 if hitbox.body_part.ends_with("torso") else 1.0
		body.friction = 0.5
		body.linear_damp = 0.4
		body.angular_damp = 1.5
		_simulator.add_child(body)
		body.set("bone_name", hitbox.bone_name)
		var center: Vector3 = shape_pose.origin
		body.body_offset = Transform3D(Basis.IDENTITY, center)
		body.joint_offset = body.body_offset.affine_inverse()
		var shape := CollisionShape3D.new()
		shape.shape = hitbox.ragdoll_shape
		shape.transform = body.body_offset.affine_inverse() * shape_pose
		body.add_child(shape)
		_bodies.append(body)
		_bone_bodies[hitbox.bone_index] = body
		if hitbox.body_part == "head":
			_head = body
			_head_rest_basis = _skeleton.get_bone_global_rest(hitbox.bone_index).basis.orthonormalized()
		if hitbox.body_part == "upper_torso":
			_chest = body
			_chest_rest_basis = _skeleton.get_bone_global_rest(hitbox.bone_index).basis.orthonormalized()
	_simulator.physical_bones_stop_simulation()
	_remote_pose = preload("res://scripts/gameplay/corpse_pose.gd").new()
	_remote_pose.name = "CorpsePose"
	_skeleton.add_child(_remote_pose)
	set_physics_process(false)


func get_bone_pose(bone_index: int) -> Transform3D:
	if _active and _bone_bodies.has(bone_index):
		var body: PhysicalBone3D = _bone_bodies[bone_index]
		return _skeleton.global_transform.affine_inverse() * body.global_transform * body.body_offset.affine_inverse()
	return _skeleton.get_bone_global_pose(bone_index)


func is_active() -> bool:
	return _active


func can_drag_body() -> bool:
	return _active and (_actor.get("_is_dead") if _actor is CharacterBody3D else _actor.get("_dead"))


func start() -> void:
	if _actor.get("_dead"):
		_start_physics(Vector3.ZERO, cabin_vehicle)


func tumble(launch: Vector3, source: StreetCar = null) -> void:
	if _active:
		return
	_tumble_start_height = _actor.global_position.y
	_start_physics(launch, source)


func _start_physics(launch := Vector3.ZERO, source: StreetCar = null) -> void:
	if _active or _bodies.is_empty() or not multiplayer.is_server():
		return
	_active = true
	_rest_timer = -1.0
	_settle_time = 0.0
	_snapshot_time = 0.0
	_quiet_samples = 0
	# A paused animation does not restore translations written by procedural
	# aim/crouch. Those offsets would become permanent lengths of un-simulated
	# intermediary bones (especially shoulders), stretching the fallen skin.
	# Freeze rotations, but restore anatomical segment lengths before handoff.
	for index in _skeleton.get_bone_count():
		if _skeleton.get_bone_parent(index) >= 0 and _skeleton.get_bone_name(index) != "Hips":
			_skeleton.set_bone_pose_position(index, _skeleton.get_bone_rest(index).origin)
	_start_exceptions = _overlapping_movers(true)
	_impact_vehicle = source.get_rid() if is_instance_valid(source) else RID()
	if _impact_vehicle.is_valid() and _impact_vehicle not in _start_exceptions:
		_start_exceptions.append(_impact_vehicle)
	_clear_start_overlaps()
	# Build joints from the posed chain. Rest-pose anchors can pull a bent
	# elbow or knee back through the furniture as soon as simulation starts.
	for body: PhysicalBone3D in _bodies:
		body.global_transform = _skeleton.global_transform * _skeleton.get_bone_global_pose(body.get_bone_id()) * body.body_offset
		if body.get_bone_id() != _bodies[0].get_bone_id():
			body.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			body.set("joint_constraints/swing_span", 55.0)
			body.set("joint_constraints/twist_span", 25.0)
	for rid: RID in _overlapping_movers():
		if rid not in _start_exceptions:
			_start_exceptions.append(rid)
	for rid: RID in _start_exceptions:
		_simulator.physical_bones_add_collision_exception(rid)
	for body: PhysicalBone3D in _bodies:
		# The corpse layer is for interaction and movement queries. Corpses
		# don't collide with each other or their own overlapping limb shapes.
		body.collision_mask = _contact_mask()
		body.collision_layer = CORPSE_LAYER
	_simulator.physical_bones_start_simulation()
	for body: CorpseBone in _bodies:
		body.track_orientation()
	_remote_pose.preserve_lengths = true
	set_physics_process(true)
	if launch.is_zero_approx():
		# Gravity owns an ordinary fall. A low horizontal nudge tips the torso.
		var fall_direction := -_actor.global_basis.z.slide(Vector3.UP).normalized()
		_bodies[0].apply_central_impulse(fall_direction * 1.5)
	else:
		# Give the whole pose the same capped motion so the joints do not whip.
		for body: CorpseBone in _bodies:
			body.linear_velocity = launch.limit_length(6.2)


func tumble_center() -> Vector3:
	return _bodies[0].global_position


func recovery_position(standing_root: Node3D) -> Vector3:
	var center := tumble_center()
	var space := get_world_3d().direct_space_state
	var excluded: Array[RID] = []
	if standing_root is CollisionObject3D:
		excluded.append(standing_root.get_rid())
	var standing := _actor.get_node_or_null("CollisionBody") as CollisionObject3D
	if standing != null:
		excluded.append(standing.get_rid())
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = 0.34
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = CONTACT_MASK
	query.margin = 0.025
	query.exclude = excluded
	var vehicles := get_tree().get_nodes_in_group(StreetCar.VEHICLE_GROUP)
	var probe_height := minf(center.y + 0.55, _tumble_start_height + RECOVERY_MAX_RISE)
	for radius: float in [0.0, 0.6, 1.2, 1.8, 2.4]:
		var samples := 1 if radius == 0.0 else 8
		for sample: int in samples:
			var offset := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(sample) / float(samples)) * radius
			var origin := Vector3(center.x, probe_height, center.z) + offset
			var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				origin, origin + Vector3.DOWN * 2.8, WORLD_LAYER, excluded))
			if floor_hit.is_empty() or not floor_hit.collider is StaticBody3D or (floor_hit.normal as Vector3).y < 0.65:
				continue
			var feet: Vector3 = floor_hit.position + Vector3.UP * 0.035
			query.transform.origin = feet + Vector3.UP * 0.9
			if space.intersect_shape(query, 1).is_empty() and not vehicles.any(
				func(car: StreetCar) -> bool:
					return car.get_world_3d() == get_world_3d() and car.blocks_standing_recovery(feet, capsule.radius)):
				return feet
	return Vector3.INF


func _clear_start_overlaps() -> void:
	# Move the whole starting pose together so wall contacts cannot pull
	# individual limbs against their joints on the first physics step.
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = WORLD_LAYER
	var standing_body := _actor.get_node_or_null("CollisionBody") as CollisionObject3D
	var excluded := _start_exceptions.duplicate()
	if standing_body != null:
		excluded.append(standing_body.get_rid())
	query.exclude = excluded
	var space := _actor.get_world_3d().direct_space_state
	var skeleton_pose := _skeleton.global_transform
	var offset := Vector3.ZERO
	var remaining := MAX_START_CLEARANCE
	for attempt: int in 6:
		var deepest := Vector3.ZERO
		for body: PhysicalBone3D in _bodies:
			var collider := body.get_child(0) as CollisionShape3D
			query.shape = collider.shape
			query.transform = skeleton_pose * _skeleton.get_bone_global_pose(body.get_bone_id()) * body.body_offset * collider.transform
			query.transform.origin += offset
			var contacts := space.collide_shape(query, 8)
			for index: int in range(0, contacts.size(), 2):
				var separation := contacts[index + 1] - contacts[index]
				if absf(separation.y) >= Vector2(separation.x, separation.z).length():
					continue
				separation.y = 0.0
				if separation.length_squared() > deepest.length_squared():
					deepest = separation
		if deepest.length_squared() < 0.000001 or remaining <= 0.0:
			break
		var correction := (deepest + deepest.normalized() * 0.004).limit_length(remaining)
		offset += correction
		remaining -= correction.length()
	if not offset.is_zero_approx():
		_actor.global_position += offset


func _overlapping_movers(use_animation_pose: bool = false) -> Array[RID]:
	var result: Array[RID] = []
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = CONTACT_MASK
	var exclude: Array[RID] = []
	var standing := _actor.get_node_or_null("CollisionBody") as CollisionObject3D
	if standing != null:
		exclude.append(standing.get_rid())
	query.exclude = exclude
	var space := get_world_3d().direct_space_state
	for body: PhysicalBone3D in _bodies:
		var shape := body.get_child(0) as CollisionShape3D
		query.shape = shape.shape
		if use_animation_pose:
			query.transform = _skeleton.global_transform * _skeleton.get_bone_global_pose(body.get_bone_id()) * body.body_offset * shape.transform
		else:
			query.transform = shape.global_transform
		for contact: Dictionary in space.intersect_shape(query, 12):
			var collider := contact.collider as PhysicsBody3D
			if (collider is RigidBody3D or collider is CharacterBody3D) and contact.rid not in result:
				result.append(contact.rid)
	return result


func stop() -> void:
	stop_drag()
	for rid: RID in _player_exceptions + _start_exceptions:
		_simulator.physical_bones_remove_collision_exception(rid)
	_player_exceptions.clear()
	_start_exceptions.clear()
	_impact_vehicle = RID()
	cabin_vehicle = null
	_player_contact_time = 0.0
	_active = false
	_parked = false
	set_physics_process(false)
	_remote_pose.poses.clear()
	_remote_pose.preserve_lengths = false
	_simulator.active = true
	_simulator.physical_bones_stop_simulation()
	for body: PhysicalBone3D in _bodies:
		body.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		body.collision_layer = 0
		body.collision_mask = 0
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
	_skeleton.reset_bone_poses()
	_controller.set_pose_updates_enabled(true)


func apply_shot_impulse(bone_index: int, impulse: Vector3) -> void:
	if not _active or _parked or not multiplayer.is_server() or not _simulator.active:
		return
	var body := _bone_bodies.get(bone_index) as PhysicalBone3D
	if body != null:
		body.apply_central_impulse(impulse.slide(Vector3.UP).limit_length(0.32))


func try_drag(actor: CharacterBody3D, body: PhysicalBone3D) -> bool:
	if not multiplayer.is_server() or not can_drag_body() or is_instance_valid(_drag_actor):
		return false
	if actor.get("_is_dead") == true or actor.get("_dragged_corpse") != null:
		return false
	if actor.get("_safe_carrier") != null or actor.get("loot_carrier").held_loot != null:
		return false
	if _chest == null or body not in _bodies or not body.is_simulating_physics() or actor.global_position.distance_to(body.global_position) > 3.0:
		return false
	var ray := actor.get_node("Camera3D/InteractionRay") as RayCast3D
	ray.force_raycast_update()
	if ray.get_collider() != body:
		return false
	_wake()
	_drag_actor = actor
	_drag_body = body
	_drag_facing = -actor.global_basis.z.slide(Vector3.UP).normalized()
	_drag_clearance.exclude = [actor.get_rid()]
	actor.set("_dragged_corpse", self)
	_exclude_player_contact(actor)
	return true


func stop_drag() -> void:
	if is_instance_valid(_drag_actor):
		_drag_actor.set("_dragged_corpse", null)
		_settle_time = 0.0
	_drag_actor = null
	_drag_body = null


func _exclude_player_contact(actor: CharacterBody3D) -> void:
	var rid := actor.get_rid()
	if rid not in _player_exceptions:
		_player_exceptions.append(rid)
		_simulator.physical_bones_add_collision_exception(rid)


func push_from_player(actor: CharacterBody3D, direction: Vector3, delta: float) -> void:
	if not _active or not multiplayer.is_server() or not _simulator.active:
		return
	_exclude_player_contact(actor)
	if is_instance_valid(_drag_actor) or (_bodies[0].global_position - actor.global_position).dot(direction) <= 0.0:
		return
	_wake()
	_player_contact_time = 0.35
	var pelvis := _bodies[0]
	var along := pelvis.linear_velocity.dot(direction)
	var force := clampf((1.15 - along) * 300.0, 0.0, 260.0)
	pelvis.apply_central_impulse(direction * force * delta)


func _physics_process(delta: float) -> void:
	if not _active or not multiplayer.is_server():
		return
	# A disconnected guest keeps its last pose until the next room reset.
	if not _simulator.active:
		stop_drag()
		return
	if is_instance_valid(cabin_vehicle):
		var local := cabin_vehicle.to_local(tumble_center()).abs()
		if local.x > 1.6 or local.z > 2.7:
			cabin_vehicle = null
			for body: CorpseBone in _bodies:
				body.collision_mask = CONTACT_MASK
		elif _parked and not cabin_vehicle.is_stopped():
			_wake()
	if is_instance_valid(_drag_actor):
		if not is_instance_valid(_drag_body) or _drag_actor.get("_is_dead") == true or _drag_actor.global_position.distance_to(_drag_body.global_position) > 4.0:
			stop_drag()
		else:
			_update_drag(delta)
	elif _drag_body != null:
		stop_drag()
	if is_instance_valid(_drag_actor):
		_quiet_samples = 0
	elif not _parked:
		_check_rest(delta)
	_player_contact_time = maxf(0.0, _player_contact_time - delta)
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	_snapshot_time += delta
	var interval := 0.5 if _parked else 0.05
	if _snapshot_time >= interval and multiplayer.has_multiplayer_peer() and not multiplayer.get_peers().is_empty():
		_snapshot_time = 0.0
		var poses: Array[Transform3D] = []
		for body: PhysicalBone3D in _bodies:
			poses.append(get_bone_pose(body.get_bone_id()))
		var drag_path: NodePath = _actor.get_parent().get_path_to(_drag_actor) if is_instance_valid(_drag_actor) else NodePath()
		_receive_pose.rpc(_round_generation(), _actor.global_transform, poses, drag_path)


func get_underarm_grip(right: bool) -> Transform3D:
	var chest_pose := _chest.global_transform * _chest.body_offset.affine_inverse()
	# Both wrists belong to the carrier's frame. A face-up or reversed
	# corpse must never swap the hands or roll the wrists during pickup.
	var forward := -_drag_actor.global_basis.z.slide(Vector3.UP).normalized()
	var carrier_right := forward.cross(Vector3.UP)
	var side := 1.0 if right else -1.0
	var point := chest_pose.origin + carrier_right * (side * 0.16) - forward * 0.055 - Vector3.UP * 0.025
	var fingers := (forward - Vector3.UP * 0.25).normalized()
	return Transform3D(Basis(carrier_right, fingers, carrier_right.cross(fingers)), point)


func _update_drag(delta: float) -> void:
	var desired_facing := -_drag_actor.global_basis.z.slide(Vector3.UP).normalized()
	var turn := _drag_facing.signed_angle_to(desired_facing, Vector3.UP)
	_drag_facing = _drag_facing.rotated(Vector3.UP, clampf(turn, -1.8 * delta, 1.8 * delta))
	var facing := _drag_facing
	var pelvis := _bodies[0]
	var target := _drag_actor.global_position + facing * 0.53 + Vector3.UP * 0.34
	var offset := _clear_drag_target(pelvis.global_position, target) - pelvis.global_position
	offset.y = minf(offset.y, 0.12)
	var desired_velocity := (offset * 3.5).limit_length(2.4)
	var force := (desired_velocity - pelvis.linear_velocity) * 95.0
	pelvis.apply_central_impulse(force.limit_length(190.0) * delta)

	# Support the upper torso and guide its facing independently of the legs.
	var chest_target := target - facing * 0.20 + Vector3.UP * 0.46
	var chest_velocity := ((_clear_drag_target(_chest.global_position, chest_target) - _chest.global_position) * 5.0).limit_length(2.0)
	var support := (chest_velocity - _chest.linear_velocity) * 78.0 + Vector3.UP * 70.0
	_chest.apply_central_impulse(support.limit_length(150.0) * delta)
	var chest_basis := Basis.looking_at(-facing, Vector3.UP - facing * 0.32) * _chest_rest_basis
	_guide_drag_rotation(_chest, chest_basis, 16.0, delta)
	if _head != null:
		var head_basis := Basis.looking_at(-facing + Vector3.UP * 0.20) * _head_rest_basis
		_guide_drag_rotation(_head, head_basis, 3.5, delta)
	_player_contact_time = 0.35


func _clear_drag_target(from: Vector3, target: Vector3) -> Vector3:
	var motion := (target - from).slide(Vector3.UP)
	if motion.is_zero_approx():
		return target
	_drag_clearance.transform = Transform3D(Basis.IDENTITY, from)
	_drag_clearance.motion = motion
	var sweep := get_world_3d().direct_space_state.cast_motion(_drag_clearance)
	return target - motion * (1.0 - sweep[0]) if sweep.size() == 2 else target


func get_drag_walk_factor(actor: CharacterBody3D) -> float:
	# Wait for the body to follow a sharp turn before walking away again.
	var facing := -actor.global_basis.z.slide(Vector3.UP).normalized()
	var toward_body := (_chest.global_position - actor.global_position).slide(Vector3.UP)
	var alignment := minf(facing.dot(_drag_facing), facing.dot(toward_body.normalized()))
	return smoothstep(0.1, 0.7, alignment)


func limit_drag_velocity(actor: CharacterBody3D, requested: Vector3) -> Vector3:
	if requested.is_zero_approx():
		return requested
	var facing := -actor.global_basis.z.slide(Vector3.UP).normalized()
	var right := facing.cross(Vector3.UP)
	var gap := (_chest.global_position - actor.global_position).slide(Vector3.UP)
	var depth := gap.dot(facing)
	var forward_speed := requested.dot(facing)
	var side_speed := requested.dot(right)
	if forward_speed > 0.0:
		# Brake before the player's capsule reaches the held torso.
		forward_speed *= smoothstep(0.24, 0.47, depth)
	else:
		forward_speed *= 1.0 - smoothstep(0.62, 0.97, depth)
	var side_error := -gap.dot(right) * signf(side_speed)
	side_speed *= 1.0 - smoothstep(0.18, 0.46, side_error)
	var adjusted := (facing * forward_speed + right * side_speed) * get_drag_walk_factor(actor)
	if adjusted.is_zero_approx():
		return Vector3.ZERO
	# A short look-ahead lets the player brake with the body at solid walls.
	var motion := adjusted.normalized() * 0.22
	var chest_start := _chest.global_position
	var hips_start := _bodies[0].global_position
	var chest_clearance := _clear_drag_target(chest_start, chest_start + motion) - chest_start
	var hips_clearance := _clear_drag_target(hips_start, hips_start + motion) - hips_start
	var clearance := minf(chest_clearance.length(), hips_clearance.length())
	return adjusted * clampf(clearance / motion.length(), 0.0, 1.0)


func _guide_drag_rotation(body: PhysicalBone3D, target: Basis, torque_limit: float, delta: float) -> void:
	var current := body.global_basis.orthonormalized().get_rotation_quaternion()
	var difference := (target.get_rotation_quaternion() * current.inverse()).normalized()
	if difference.w < 0.0:
		difference = -difference
	var angle := difference.get_angle()
	var turn := difference.get_axis() * angle if angle > 0.001 else Vector3.ZERO
	var torque := (turn * torque_limit - body.angular_velocity * (torque_limit * 0.25)).limit_length(torque_limit)
	PhysicsServer3D.body_apply_torque_impulse(body.get_rid(), torque * delta)


func _check_rest(delta: float) -> void:
	_rest_timer += delta
	_settle_time += delta
	if _rest_timer < REST_SAMPLE_INTERVAL:
		return
	_rest_timer = 0.0
	if is_instance_valid(cabin_vehicle) and not cabin_vehicle.is_stopped():
		return
	if not _start_exceptions.is_empty():
		var overlaps := _overlapping_movers()
		for rid: RID in _start_exceptions.duplicate():
			if rid != _impact_vehicle and rid not in overlaps:
				if rid not in _player_exceptions:
					_simulator.physical_bones_remove_collision_exception(rid)
				_start_exceptions.erase(rid)
	if _settle_time >= max_settle_time and _player_contact_time <= 0.0 and _has_floor_support():
		_park()
		return
	for body: PhysicalBone3D in _bodies:
		if body.linear_velocity.length_squared() > REST_LINEAR_SPEED_SQUARED \
				or body.angular_velocity.length_squared() > REST_ANGULAR_SPEED_SQUARED:
			_quiet_samples = 0
			return
	_quiet_samples += 1
	if _quiet_samples >= 3:
		_park()


func _has_floor_support() -> bool:
	var hips := _bodies[0]
	if absf(hips.linear_velocity.y) > 0.65:
		return false
	var pelvis := hips.global_position
	var ray := PhysicsRayQueryParameters3D.create(pelvis, pelvis + Vector3.DOWN * 0.28, _contact_mask(),
		_start_exceptions + _player_exceptions)
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _contact_mask() -> int:
	# Vehicle driving shapes are solid boxes. The detailed cabin surfaces
	# support a seated ragdoll without letting its bones push the chassis.
	return CONTACT_MASK | (StreetCarDamage.GRENADE_LAYER if is_instance_valid(cabin_vehicle) else 0)


func _park() -> void:
	# Keep the interaction rays and posed damage surfaces, while freeing the
	# dynamic solver and per-frame hitbox updates for objects that still move.
	_parked = true
	_snapshot_time = 0.5
	for body: PhysicalBone3D in _bodies:
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		PhysicsServer3D.body_set_mode(body.get_rid(), PhysicsServer3D.BODY_MODE_STATIC)
		if disable_physics_on_park:
			body.collision_layer = 0
			body.collision_mask = 0
	if _controller != null:
		_controller.set_pose_updates_enabled(false)
	if disable_physics_on_park:
		set_physics_process(false)


func _wake() -> void:
	_quiet_samples = 0
	if not _parked:
		return
	_parked = false
	_rest_timer = -0.5
	_settle_time = 0.0
	_snapshot_time = 0.05
	for body: CorpseBone in _bodies:
		body.track_orientation()
		PhysicsServer3D.body_set_mode(body.get_rid(), PhysicsServer3D.BODY_MODE_RIGID)
	_controller.set_pose_updates_enabled(true)


@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_pose(generation: int, actor_transform: Transform3D, poses: Array[Transform3D], drag_path: NodePath) -> void:
	if generation != _round_generation() or poses.size() != _bodies.size():
		return
	if not _active:
		_active = true
		_simulator.active = false
		_remote_pose.preserve_lengths = true
		_actor.set("_dead", true)
		_actor.set("_health", 0.0)
		_actor.call("_disable_standing_collision")
		var animation := _actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
		animation.pause()
	var drag_actor := _actor.get_parent().get_node_or_null(drag_path) as CharacterBody3D if not drag_path.is_empty() else null
	if drag_actor != _drag_actor:
		stop_drag()
		_drag_actor = drag_actor
		if _drag_actor != null:
			_drag_actor.set("_dragged_corpse", self)
	_actor.global_transform = actor_transform
	for index: int in _bodies.size():
		_remote_pose.poses[_bodies[index].get_bone_id()] = poses[index]
		_bodies[index].global_transform = _skeleton.global_transform * poses[index] * _bodies[index].body_offset
		_bodies[index].collision_layer = CORPSE_LAYER


func _exit_tree() -> void:
	stop_drag()


func _round_generation() -> int:
	# The room generation also works for a guest joining after earlier resets.
	var room_generation: Variant = _actor.get_parent().get("round_generation")
	return int(room_generation) if room_generation != null else int(_actor.get("_reset_generation"))
