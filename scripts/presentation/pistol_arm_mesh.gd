extends SkeletonModifier3D
## Builds the viewmodel sleeves and preserves volume where the arm bones meet.

const ClosedSleeveMesh := preload("res://scripts/presentation/robber_sleeve_mesh.gd")
const ReloadHandoff := preload("res://scripts/presentation/reload_handoff.gd")
const PISTOL_REACH_RESERVE := 0.014
const SLEEVE_END_CLEARANCE := 0.085
const GRIP_WRIST_LIMIT := deg_to_rad(58.0)
const GRIP_ELBOW_LIMIT := deg_to_rad(145.0)
const GRIP_SHOULDER_TRAVEL := 0.30

class Arm:
	var is_left: bool
	var upper: int
	var lower: int
	var hand: int
	var shoulder: Vector3
	var lower_rest: Transform3D
	var hand_rest: Transform3D
	var reach: float
	var minimum_grip_span: float

class Bend:
	var joint_bone: int
	var bend_bone: int
	var start_bind: int
	var end_bind: int
	var bend_bind: int
	var angle_fraction: float

var rifle_sleeves := ArrayMesh.new()
var pistol_sleeves := ArrayMesh.new()
var use_pistol_sleeves := true
var tracksuit := false
var fit_grip_bend := false
var free_support_hand := 0.0
var left_ik: SkeletonIK3D
var right_ik: SkeletonIK3D
var _arms: Array[Arm] = []
var _elbows: Array[Bend] = []
var _pistol_bends: Array[Bend] = []
var _sleeve_plane: Plane


func build_sleeves(source: MeshInstance3D, skeleton: Skeleton3D, skin: Skin,
		hands_mesh: MeshInstance3D = null) -> void:
	var source_mesh := source.mesh as ArrayMesh
	if source_mesh == null or source_mesh.get_surface_count() == 0 or skin == null:
		return
	var bindings_by_name: Dictionary[StringName, int] = {}
	for bind_index in skin.get_bind_count():
		var bone_name := skin.get_bind_name(bind_index)
		if bone_name.is_empty():
			var bone_index := skin.get_bind_bone(bind_index)
			if bone_index < 0 or bone_index >= skeleton.get_bone_count():
				continue
			bone_name = StringName(skeleton.get_bone_name(bone_index))
		bindings_by_name[bone_name] = bind_index
	for side in ["Left", "Right"]:
		var upper_name := StringName(side + "UpperArm")
		var lower_name := StringName(side + "LowerArm")
		var arm := Arm.new()
		arm.is_left = side == "Left"
		arm.upper = skeleton.find_bone(upper_name)
		arm.lower = skeleton.find_bone(lower_name)
		arm.hand = skeleton.find_bone(side + "Hand")
		if arm.upper >= 0 and arm.lower >= 0 and arm.hand >= 0:
			arm.shoulder = skeleton.get_bone_global_rest(arm.upper).origin
			arm.lower_rest = skeleton.get_bone_rest(arm.lower)
			arm.hand_rest = skeleton.get_bone_rest(arm.hand)
			var upper_length := arm.lower_rest.origin.length()
			var forearm_length := arm.hand_rest.origin.length()
			arm.reach = upper_length + forearm_length - PISTOL_REACH_RESERVE
			arm.minimum_grip_span = sqrt(upper_length ** 2 + forearm_length ** 2 +
				2.0 * upper_length * forearm_length * cos(GRIP_ELBOW_LIMIT))
			_arms.append(arm)
		if bindings_by_name.has(upper_name) and bindings_by_name.has(lower_name):
			var upper_bind := bindings_by_name[upper_name]
			var lower_bind := bindings_by_name[lower_name]
			var elbow := _add_bend(skeleton, skin, side + "SleeveBend", lower_name, upper_bind, lower_bind)
			_elbows.append(elbow)
			# Add two steps around the existing half-angle bend for the tighter pistol pose.
			_pistol_bends.append(_add_bend(skeleton, skin, side + "SleeveBendQuarter", lower_name,
				upper_bind, elbow.bend_bind, 0.25))
			_pistol_bends.append(_add_bend(skeleton, skin, side + "SleeveBendThreeQuarters", lower_name,
				elbow.bend_bind, lower_bind, 0.75))
	# The tracksuit's prepared sleeve cloth and cuff materials are its last two surfaces.
	var surface_count := source_mesh.get_surface_count()
	var cloth_surface := surface_count - 2 if tracksuit else 0
	var cuff_surface := surface_count - 1 if tracksuit else mini(1, surface_count - 1)
	var cuff_radius := _resolve_cuff_radius(source, hands_mesh, skeleton)
	source_mesh = ClosedSleeveMesh.build(skeleton, bindings_by_name,
		source.get_active_material(cloth_surface), source.get_active_material(cuff_surface), true, cuff_radius)
	for surface_index in source_mesh.get_surface_count():
		var arrays := source_mesh.surface_get_arrays(surface_index)
		var format := source_mesh.surface_get_format(surface_index)
		var flags := format & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
		var weights_per_vertex := 8 if format & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS else 4
		var material := source_mesh.surface_get_material(surface_index)
		_apply_bend_weights(arrays, weights_per_vertex, _elbows)
		if not tracksuit:
			rifle_sleeves.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
			rifle_sleeves.surface_set_material(rifle_sleeves.get_surface_count() - 1, material)
		_apply_bend_weights(arrays, weights_per_vertex, _pistol_bends)
		pistol_sleeves.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		pistol_sleeves.surface_set_material(pistol_sleeves.get_surface_count() - 1, material)
	if tracksuit:
		rifle_sleeves = pistol_sleeves


static func _resolve_cuff_radius(garment: MeshInstance3D, hands_mesh: MeshInstance3D, skeleton: Skeleton3D) -> float:
	var wrist_r := 0.049
	if skeleton != null:
		var hand_idx := skeleton.find_bone(&"RightHand")
		var lower_idx := skeleton.find_bone(&"RightLowerArm")
		if hand_idx >= 0 and lower_idx >= 0:
			var rw := skeleton.get_bone_global_rest(hand_idx).origin
			var axis := (rw - skeleton.get_bone_global_rest(lower_idx).origin).normalized()
			var max_hand := _sample_arm_radius(hands_mesh, rw, axis, -0.045, 0.005)
			var max_cloth := _sample_arm_radius(garment, rw, axis, -0.050, 0.012)
			if max_hand > 0.01:
				wrist_r = maxf(max_hand + 0.004, max_cloth * 0.96)
			elif max_cloth > 0.01:
				wrist_r = max_cloth
	return clampf(wrist_r, 0.045, 0.056)


static func _sample_arm_radius(mesh_node: MeshInstance3D, rw: Vector3, axis: Vector3, min_d: float, max_d: float) -> float:
	if mesh_node == null or mesh_node.mesh == null:
		return 0.0
	var max_r := 0.0
	for surface: int in mesh_node.mesh.get_surface_count():
		var arr := mesh_node.mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			if v.x >= -0.25:
				continue
			var rel := v - rw
			var d := rel.dot(axis)
			if d >= min_d and d <= max_d:
				max_r = maxf(max_r, (rel - axis * d).length())
	return max_r


func _add_bend(skeleton: Skeleton3D, skin: Skin, bone_name: String, joint_name: StringName,
		start_bind: int, end_bind: int, angle_fraction: float = 0.5) -> Bend:
	var bend := Bend.new()
	bend.joint_bone = skeleton.find_bone(joint_name)
	bend.start_bind = start_bind
	bend.end_bind = end_bind
	bend.angle_fraction = angle_fraction
	bend.bend_bone = skeleton.get_bone_count()
	skeleton.add_bone(bone_name)
	skeleton.set_bone_parent(bend.bend_bone, skeleton.get_bone_parent(bend.joint_bone))
	skeleton.set_bone_rest(bend.bend_bone, skeleton.get_bone_rest(bend.joint_bone))
	skeleton.reset_bone_pose(bend.bend_bone)
	bend.bend_bind = skin.get_bind_count()
	skin.add_bind(bend.bend_bone, skin.get_bind_pose(end_bind))
	return bend


func limit_shoulder_shift(shift: float, direction: Vector3, left_grip: Vector3, right_grip: Vector3) -> float:
	var skeleton := get_skeleton()
	var local_direction := (skeleton.global_basis.inverse() * direction).normalized()
	for arm in _arms:
		var grip := left_grip if arm.is_left else right_grip
		var offset := skeleton.to_local(grip) - arm.shoulder
		# Intersect the shoulder's path with the sphere it can reach from the grip.
		var sideways := offset.slide(local_direction)
		var depth := sqrt(maxf(0.0, arm.reach * arm.reach - sideways.length_squared()))
		shift = minf(shift, offset.dot(local_direction) + depth)
	return maxf(0.0, shift)


func grip_reach_correction(left_grip: Vector3, right_grip: Vector3) -> Vector3:
	var skeleton := get_skeleton()
	var correction := Vector3.ZERO
	# Moving the shoulder base into both reach spheres keeps the gloves on their grips.
	for pass_index: int in 3:
		for arm: Arm in _arms:
			var grip := left_grip if arm.is_left else right_grip
			var reach := skeleton.to_local(grip) - arm.shoulder - correction
			correction += reach - reach.limit_length(arm.reach)
	return skeleton.global_basis * correction.limit_length(0.075)


func fit_reaching_shoulders(camera: Camera3D, left_grip: Vector3, right_grip: Vector3) -> void:
	var skeleton := get_skeleton()
	var camera_origin := skeleton.to_local(camera.global_position)
	var slope := 1.0 / camera.get_camera_projection().y.y
	var frame_normal := (skeleton.global_basis.inverse() * camera.global_basis * Vector3(0, 1, -slope)).normalized()
	_sleeve_plane = Plane(frame_normal, frame_normal.dot(camera_origin) - SLEEVE_END_CLEARANCE)
	for arm: Arm in _arms:
		var grip := skeleton.to_local(left_grip if arm.is_left else right_grip)
		var shoulder := skeleton.get_bone_global_pose(arm.upper)
		var fitted := _fit_shoulder(shoulder.origin, grip, arm)
		if not shoulder.origin.is_equal_approx(fitted):
			shoulder.origin = fitted
			skeleton.set_bone_global_pose(arm.upper, shoulder)


func _fit_shoulder(anchor: Vector3, grip: Vector3, arm: Arm) -> Vector3:
	var fitted := grip + (anchor - grip).limit_length(arm.reach)
	var in_frame := _sleeve_plane.distance_to(fitted)
	var normal := _sleeve_plane.normal
	if in_frame > 0.0:
		# The circle where the bottom of the camera crosses the arm's reach sphere.
		var wrist_to_plane := _sleeve_plane.distance_to(grip)
		var center := grip - normal * minf(wrist_to_plane, arm.reach)
		var radius := sqrt(maxf(0.0, arm.reach ** 2 - wrist_to_plane ** 2))
		fitted = center + (_sleeve_plane.project(fitted) - center).limit_length(radius)
	var span := fitted - grip
	if span.length_squared() < arm.minimum_grip_span ** 2:
		# Move away from the screen and wrist so the elbow cannot double back.
		var lateral := span.slide(normal)
		var depth := sqrt(maxf(0.0, arm.minimum_grip_span ** 2 - lateral.length_squared()))
		fitted = grip + lateral - normal * depth
	return fitted


func reset_shoulder_positions() -> void:
	var skeleton := get_skeleton()
	for arm: Arm in _arms:
		skeleton.set_bone_pose_position(arm.upper, skeleton.get_bone_rest(arm.upper).origin)


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if fit_grip_bend and not _sleeve_plane.normal.is_zero_approx():
		for arm: Arm in _arms:
			var ik := left_ik if arm.is_left else right_ik
			_fit_wrist_bend(skeleton, arm, skeleton.global_transform.affine_inverse() * ik.target)
	if use_pistol_sleeves or tracksuit:
		for arm in _arms:
			_align_arm_roll(skeleton, arm)
	for elbow in _elbows:
		_update_bend(skeleton, elbow)
	if use_pistol_sleeves or tracksuit:
		for bend in _pistol_bends:
			_update_bend(skeleton, bend)


func _fit_wrist_bend(skeleton: Skeleton3D, arm: Arm, wrist: Transform3D) -> void:
	var hand := skeleton.get_bone_global_pose(arm.hand)
	var forearm := skeleton.get_bone_global_pose(arm.lower)
	var shoulder := skeleton.get_bone_global_pose(arm.upper)
	var forearm_axis := forearm.origin.direction_to(hand.origin)
	var straight := (wrist.basis * arm.hand_rest.basis.inverse() * arm.hand_rest.origin).normalized()
	var wrist_bend := forearm_axis.angle_to(straight)
	if wrist_bend <= GRIP_WRIST_LIMIT:
		return
	var upper_length := arm.lower_rest.origin.length()
	var forearm_length := arm.hand_rest.origin.length()
	var correction := wrist_bend - GRIP_WRIST_LIMIT
	var allowed_bend := maxf(0.0, GRIP_WRIST_LIMIT - correction * 0.45)
	var comfortable_axis := straight.slerp(forearm_axis, allowed_bend / wrist_bend).normalized()
	var preferred_elbow := wrist.origin - comfortable_axis * forearm_length
	var anchor := preferred_elbow + preferred_elbow.direction_to(shoulder.origin) * upper_length
	anchor = shoulder.origin + (anchor - shoulder.origin).limit_length(GRIP_SHOULDER_TRAVEL)
	anchor = _fit_shoulder(anchor, wrist.origin, arm)
	var span := wrist.origin - anchor
	var distance := span.length()
	if distance <= absf(upper_length - forearm_length) + 0.001:
		return
	var axis := span / distance
	var along := (upper_length ** 2 - forearm_length ** 2 + distance ** 2) / (2.0 * distance)
	var bend := (preferred_elbow - anchor).slide(axis).normalized()
	if bend.is_zero_approx():
		bend = (forearm.origin - anchor).slide(axis).normalized()
	var elbow := anchor + axis * along + bend * sqrt(maxf(0.0, upper_length ** 2 - along ** 2))
	var final_axis := elbow.direction_to(wrist.origin)
	if arm.is_left and free_support_hand > 0.0:
		# The hand can relax during the gap between the old and new magazine.
		wrist.basis = ReloadHandoff.relax_wrist(wrist.basis, straight, final_axis, GRIP_WRIST_LIMIT, free_support_hand)
	# Rotate each segment into place and preserve the wrist's weapon transform.
	shoulder.basis = Basis(Quaternion(shoulder.origin.direction_to(forearm.origin), anchor.direction_to(elbow))) * shoulder.basis
	forearm.basis = Basis(Quaternion(forearm_axis, final_axis)) * forearm.basis
	shoulder.origin = anchor
	forearm.origin = elbow
	skeleton.set_bone_global_pose(arm.upper, shoulder)
	skeleton.set_bone_global_pose(arm.lower, forearm)
	skeleton.set_bone_global_pose(arm.hand, wrist)


func _align_arm_roll(skeleton: Skeleton3D, arm: Arm) -> void:
	var upper := skeleton.get_bone_global_pose(arm.upper)
	var lower := skeleton.get_bone_global_pose(arm.lower)
	var hand := skeleton.get_bone_global_pose(arm.hand)
	# Carry the grip's roll through the sleeve while keeping the solved joint positions.
	var forearm_roll := _align_to_child(lower, hand, arm.hand_rest)
	lower.basis = _blend_roll(lower.basis, forearm_roll, 0.7 if tracksuit else 1.0)
	var upper_roll := _align_to_child(upper, lower, arm.lower_rest)
	upper.basis = _blend_roll(upper.basis, upper_roll, 0.4 if tracksuit else 1.0)
	skeleton.set_bone_global_pose(arm.upper, upper)
	skeleton.set_bone_global_pose(arm.lower, lower)
	skeleton.set_bone_global_pose(arm.hand, hand)


static func _blend_roll(current: Basis, target: Quaternion, weight: float) -> Basis:
	# IK and held-prop poses can carry scale and slight shear through the bone chain.
	var roll := current.get_rotation_quaternion().slerp(target, weight)
	return Basis(roll).scaled_local(current.get_scale())


static func _align_to_child(parent: Transform3D, child: Transform3D, child_rest: Transform3D) -> Quaternion:
	var aligned := child.basis.get_rotation_quaternion() * child_rest.basis.get_rotation_quaternion().inverse()
	var from := (aligned * child_rest.origin).normalized()
	var to := (child.origin - parent.origin).normalized()
	return (Quaternion(from, to) * aligned).normalized()


func _update_bend(skeleton: Skeleton3D, bend: Bend) -> void:
	var rest := skeleton.get_bone_rest(bend.joint_bone).basis.get_rotation_quaternion()
	var bent := skeleton.get_bone_pose_rotation(bend.joint_bone)
	skeleton.set_bone_pose_rotation(bend.bend_bone, rest.slerp(bent, bend.angle_fraction))
	skeleton.set_bone_pose_position(bend.bend_bone, skeleton.get_bone_pose_position(bend.joint_bone))


func _apply_bend_weights(arrays: Array, weights_per_vertex: int, bends: Array[Bend]) -> void:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	for bend in bends:
		for first in range(0, bones.size(), weights_per_vertex):
			var start := -1
			var end := -1
			for index in range(first, first + weights_per_vertex):
				if bones[index] == bend.start_bind and weights[index] > 0.0:
					start = index
				elif bones[index] == bend.end_bind and weights[index] > 0.0:
					end = index
			if start == -1 or end == -1:
				continue
			# Move an equal share from the two neighboring bones to their midpoint.
			# Reuse the smaller slot to keep the original weight count and sum.
			var smaller := start if weights[start] < weights[end] else end
			var larger := end if smaller == start else start
			weights[larger] -= weights[smaller]
			weights[smaller] *= 2.0
			bones[smaller] = bend.bend_bind
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
