extends SkeletonModifier3D
## Apply the Blender arm pose after wrist IK and before deforming the sleeves.

const POSE := preload("res://assets/weapons/hk416/grip_pose.gd")
var model: HK416Model
var grip_weight := 1.0
var support_override := 0.0
var support_target := Transform3D.IDENTITY
var fit_arm_lengths := false


func _process_modification_with_delta(_delta: float) -> void:
	if grip_weight <= 0.0 or not is_instance_valid(model):
		return
	var sk := get_skeleton()
	var to_skeleton := sk.global_transform.affine_inverse()
	var gun := to_skeleton * model.global_transform
	var hand_stop := bool(model.module_mask & HK416Model.Module.HAND_STOP)
	var authored_support_arm := bool(model.module_mask & (HK416Model.Module.FOREGRIP | HK416Model.Module.HAND_STOP))
	for side in ["Right", "Left"] if authored_support_arm else ["Right"]:
		var weight: float = grip_weight * (1.0 - support_override) if side == "Left" else grip_weight
		if weight <= 0.001:
			continue
		var upper_idx := sk.find_bone(side + "UpperArm")
		var lower_idx := sk.find_bone(side + "LowerArm")
		var hand_idx := sk.find_bone(side + "Hand")
		var use_hand_stop: bool = side == "Left" and hand_stop
		var frames := POSE.HAND_STOP_ARM_FRAMES if use_hand_stop else POSE.ARM_FRAMES
		var upper: Transform3D = gun * frames[side + "UpperArm"]
		var lower: Transform3D = gun * frames[side + "LowerArm"]
		var wrist: Transform3D = model.get_node("LeftHandGrip").transform if use_hand_stop else frames[side + "Hand"]
		var hand := gun * wrist
		var link := lower.origin - upper.origin
		var wrist_offset := lower.affine_inverse() * hand.origin
		if fit_arm_lengths:
			wrist_offset = wrist_offset.normalized() * sk.get_bone_rest(hand_idx).origin.length()
		if side == "Left":
			hand = to_skeleton * support_target
		# Follow the animated wrist throughout the reach for the magazine.
		# Blending local arm transforms would pull the hand off its target.
		var cur_basis := sk.get_bone_global_pose(lower_idx).basis.orthonormalized()
		lower.basis = cur_basis.slerp(lower.basis.orthonormalized(), weight).orthonormalized()
		lower.origin = hand.origin - lower.basis * wrist_offset
		# Point the open end of the sleeve back towards the camera rig's
		# shoulder while keeping its length and the authored elbow position.
		var shoulder := sk.get_bone_global_pose(upper_idx).origin
		var reach := lower.origin - shoulder
		var along := link.normalized()
		upper.basis = Basis(Quaternion(along, reach.normalized())) * upper.basis
		var upper_length := sk.get_bone_rest(lower_idx).origin.length() if fit_arm_lengths else link.length()
		upper.origin = lower.origin - reach.normalized() * upper_length
		sk.set_bone_global_pose(upper_idx, upper)
		sk.set_bone_global_pose(lower_idx, lower)
		sk.set_bone_global_pose(hand_idx, hand)
