class_name HumanoidRagdoll
extends Node3D
## Physical bones own the corpse pose. The actor root and session stay stable.

const BONE_SCRIPT = preload("res://scripts/gameplay/corpse_bone.gd")
const CORPSE_LAYER: int = 8
const REST_SAMPLE_INTERVAL := 0.25
const REST_LINEAR_SPEED_SQUARED := 0.16 * 0.16
const REST_ANGULAR_SPEED_SQUARED := 2.5 * 2.5
var _actor: Node3D
var _skeleton: Skeleton3D
var _simulator: PhysicalBoneSimulator3D
var _bodies: Array[PhysicalBone3D] = []
var _active: bool = false
var _drag_actor: CharacterBody3D
var _drag_body: PhysicalBone3D
var _rest_timer := 0.0
var _quiet_samples := 0
var _parked := false
var _snapshot_time: float = 0.0
var _bone_bodies: Dictionary = {}
var _remote_pose: SkeletonModifier3D


func _ready() -> void:
	_actor = get_parent() as Node3D
	var controller := _actor.get_node("DamageHitboxes") as HumanoidHitboxController
	_skeleton = controller.get_skeleton()
	_simulator = PhysicalBoneSimulator3D.new()
	_simulator.name = "CorpseSimulator"
	_skeleton.add_child(_simulator)
	var hitboxes: Array[DamageHitbox] = controller._hitboxes.duplicate()
	hitboxes.sort_custom(func(a: DamageHitbox, b: DamageHitbox) -> bool: return a.bone_index < b.bone_index)
	for hitbox: DamageHitbox in hitboxes:
		# Keep render-mesh detail on the shot-query path.
		var shape_pose := hitbox.local_transform * hitbox.ragdoll_shape_transform
		var body: PhysicalBone3D = BONE_SCRIPT.new()
		body.name = "Body_" + String(hitbox.bone_name)
		body.set("ragdoll", self)
		body.collision_layer = 0
		body.collision_mask = 0
		body.mass = 4.0 if hitbox.body_part.ends_with("torso") else 1.0
		body.friction = 0.8
		body.linear_damp = 0.4
		body.angular_damp = 1.5
		_simulator.add_child(body)
		body.set("bone_name", hitbox.bone_name)
		var center: Vector3 = shape_pose.origin
		body.body_offset = Transform3D(Basis.IDENTITY, center)
		body.joint_offset = body.body_offset.affine_inverse()
		body.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		body.set("joint_constraints/swing_span", 55.0)
		body.set("joint_constraints/twist_span", 25.0)
		var shape := CollisionShape3D.new()
		shape.shape = hitbox.ragdoll_shape
		shape.transform = body.body_offset.affine_inverse() * shape_pose
		body.add_child(shape)
		_bodies.append(body)
		_bone_bodies[hitbox.bone_index] = body
	# Adjacent/overlapping skin envelopes must not fight the skeleton joints.
	for first: PhysicalBone3D in _bodies:
		for second: PhysicalBone3D in _bodies:
			if first != second:
				first.add_collision_exception_with(second)
	_simulator.physical_bones_stop_simulation()
	_remote_pose = preload("res://scripts/gameplay/corpse_pose.gd").new()
	_remote_pose.name = "RemoteCorpsePose"
	_skeleton.add_child(_remote_pose)


func get_bone_pose(bone_index: int) -> Transform3D:
	if _active and _bone_bodies.has(bone_index):
		var body: PhysicalBone3D = _bone_bodies[bone_index]
		return _skeleton.global_transform.affine_inverse() * body.global_transform * body.body_offset.affine_inverse()
	return _skeleton.get_bone_global_pose(bone_index)


func is_active() -> bool:
	return _active


func start() -> void:
	if _active or not multiplayer.is_server() or not _actor.get("_dead"):
		return
	_active = true
	_rest_timer = -1.0
	_quiet_samples = 0
	# A paused animation does not restore translations written by procedural
	# aim/crouch. Those offsets would become permanent lengths of un-simulated
	# intermediary bones (especially shoulders), stretching the fallen skin.
	# Freeze rotations, but restore anatomical segment lengths before handoff.
	for index in _skeleton.get_bone_count():
		if _skeleton.get_bone_parent(index) >= 0 and _skeleton.get_bone_name(index) != "Hips":
			_skeleton.set_bone_pose_position(index, _skeleton.get_bone_rest(index).origin)
	for body: PhysicalBone3D in _bodies:
		body.collision_mask = 1 | 4 | CORPSE_LAYER
		body.collision_layer = CORPSE_LAYER
	_simulator.physical_bones_start_simulation()
	# A small backward impulse breaks a perfectly balanced standing pose.
	_bodies[0].apply_central_impulse(-_actor.global_basis.z * 1.5)


func stop() -> void:
	stop_drag()
	_active = false
	_parked = false
	_remote_pose.poses.clear()
	_simulator.active = true
	_simulator.physical_bones_stop_simulation()
	for body: PhysicalBone3D in _bodies:
		body.collision_layer = 0
		body.collision_mask = 0
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
	_skeleton.reset_bone_poses()


func apply_shot_impulse(bone_index: int, impulse: Vector3) -> void:
	if not _active or not multiplayer.is_server():
		return
	for body: PhysicalBone3D in _bodies:
		if body.get_bone_id() == bone_index:
			_wake()
			body.apply_central_impulse(impulse.limit_length(4.0))
			return


func try_drag(actor: CharacterBody3D, body: PhysicalBone3D) -> bool:
	if not multiplayer.is_server() or not _active or is_instance_valid(_drag_actor):
		return false
	if actor.get("_is_dead") == true or actor.get("_dragged_corpse") != null:
		return false
	if actor.get("_safe_carrier") != null or actor.get("loot_carrier").held_loot != null:
		return false
	if body not in _bodies or not body.is_simulating_physics() or actor.global_position.distance_to(body.global_position) > 3.0:
		return false
	var ray := actor.get_node("Camera3D/InteractionRay") as RayCast3D
	ray.force_raycast_update()
	if ray.get_collider() != body:
		return false
	_wake()
	_drag_actor = actor
	_drag_body = body
	actor.set("_dragged_corpse", self)
	_simulator.physical_bones_add_collision_exception(actor.get_rid())
	return true


func stop_drag() -> void:
	if is_instance_valid(_drag_actor):
		_drag_actor.set("_dragged_corpse", null)
		if is_instance_valid(_simulator):
			_simulator.physical_bones_remove_collision_exception(_drag_actor.get_rid())
	_drag_actor = null
	_drag_body = null


func _physics_process(delta: float) -> void:
	if not _active or not multiplayer.is_server():
		return
	# A disconnected guest keeps its last pose until the next room reset.
	if not _simulator.active:
		stop_drag()
		return
	if is_instance_valid(_drag_actor):
		if not is_instance_valid(_drag_body) or _drag_actor.get("_is_dead") == true or _drag_actor.global_position.distance_to(_drag_body.global_position) > 4.0:
			stop_drag()
		else:
			var camera := _drag_actor.get_node("Camera3D") as Camera3D
			var target: Vector3 = camera.global_position - camera.global_basis.z * 1.5
			target.y = minf(target.y, _drag_actor.global_position.y + 0.65)
			var force: Vector3 = (target - _drag_body.global_position) * 180.0 - _drag_body.linear_velocity * 45.0
			# Pull the connected body mass, not just the selected 1 kg limb.
			_drag_body.apply_central_impulse(force.limit_length(300.0) * delta)
	elif _drag_body != null:
		stop_drag()
	if is_instance_valid(_drag_actor):
		_quiet_samples = 0
	elif not _parked:
		_check_rest(delta)
	_snapshot_time += delta
	if _snapshot_time >= 0.05 and multiplayer.has_multiplayer_peer() and not multiplayer.get_peers().is_empty():
		_snapshot_time = 0.0
		var poses: Array[Transform3D] = []
		for body: PhysicalBone3D in _bodies:
			poses.append(get_bone_pose(body.get_bone_id()))
		var drag_path: NodePath = _actor.get_parent().get_path_to(_drag_actor) if is_instance_valid(_drag_actor) else NodePath()
		_receive_pose.rpc(_round_generation(), _actor.global_transform, poses, drag_path)


func _check_rest(delta: float) -> void:
	_rest_timer += delta
	if _rest_timer < REST_SAMPLE_INTERVAL:
		return
	_rest_timer = 0.0
	for body: PhysicalBone3D in _bodies:
		if body.linear_velocity.length_squared() > REST_LINEAR_SPEED_SQUARED \
				or body.angular_velocity.length_squared() > REST_ANGULAR_SPEED_SQUARED:
			_quiet_samples = 0
			return
	_quiet_samples += 1
	if _quiet_samples >= 3:
		# Keep the pose and interaction shapes while removing resting limbs
		# from the dynamic contact solver. Nearby ragdolls can still land on them.
		_parked = true
		for body: PhysicalBone3D in _bodies:
			body.linear_velocity = Vector3.ZERO
			body.angular_velocity = Vector3.ZERO
			PhysicsServer3D.body_set_mode(body.get_rid(), PhysicsServer3D.BODY_MODE_STATIC)


func _wake() -> void:
	_quiet_samples = 0
	if not _parked:
		return
	_parked = false
	_rest_timer = -0.5
	for body: PhysicalBone3D in _bodies:
		PhysicsServer3D.body_set_mode(body.get_rid(), PhysicsServer3D.BODY_MODE_RIGID)


@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_pose(generation: int, actor_transform: Transform3D, poses: Array[Transform3D], drag_path: NodePath) -> void:
	if generation != _round_generation() or poses.size() != _bodies.size():
		return
	if not _active:
		_active = true
		_simulator.active = false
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
