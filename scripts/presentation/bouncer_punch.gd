extends SkeletonModifier3D
## Adds a windup, forward strike and recovery to the bouncers' authored stance.

var progress := 0.0
var left := false


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	var side := "Left" if left else "Right"
	var sign_x := 1.0 if left else -1.0
	var upper := skeleton.find_bone(side + "UpperArm")
	var lower := skeleton.find_bone(side + "LowerArm")
	var hand := skeleton.find_bone(side + "Hand")
	var swing := smoothstep(0.25, 0.49, progress) * (1.0 - smoothstep(0.52, 0.93, progress))
	var weight := smoothstep(0.0, 0.23, progress) * (1.0 - smoothstep(0.70, 1.0, progress))
	var upper_direction := Vector3(sign_x * 0.52, -0.68, -0.32).lerp(Vector3(-sign_x * 0.15, -0.13, 1.0), swing)
	_place_link(skeleton, upper, lower, upper_direction, weight)
	var lower_direction := Vector3(-sign_x * 0.12, 0.72, 0.65).lerp(Vector3(-sign_x * 0.10, -0.04, 1.0), swing)
	_place_link(skeleton, lower, hand, lower_direction, weight)
	for index: int in range(3, PistolHands.FINGER_JOINTS.size()):
		var finger := skeleton.find_bone(side + PistolHands.FINGER_JOINTS[index])
		if finger >= 0:
			var rest := skeleton.get_bone_rest(finger).basis.get_rotation_quaternion()
			var bends := PistolHands.LEFT_FINGERS if left else PistolHands.RIGHT_FINGERS
			var curl := bends[index] if left or index > 5 else bends[index + 3]
			skeleton.set_bone_pose_rotation(finger, skeleton.get_bone_pose_rotation(finger).slerp(rest * curl, weight))


func _place_link(skeleton: Skeleton3D, bone: int, tip: int, direction: Vector3, weight: float) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	var current := pose.origin.direction_to(skeleton.get_bone_global_pose(tip).origin)
	var turn := Quaternion(current, direction.normalized())
	pose.basis = Basis(Quaternion.IDENTITY.slerp(turn, weight)) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
