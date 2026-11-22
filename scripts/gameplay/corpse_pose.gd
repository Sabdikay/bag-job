extends SkeletonModifier3D
## Apply replicated poses and preserve segment lengths after physical simulation.

var preserve_lengths := false
var poses: Dictionary = {}


func _process_modification() -> void:
	var skeleton := get_skeleton()
	for bone_index: int in poses:
		skeleton.set_bone_global_pose(bone_index, poses[bone_index])

	if preserve_lengths:
		# Physics joints can separate under contact pressure. Keep their
		# rotations and the pelvis motion, but never stretch the skin chain.
		for index: int in skeleton.get_bone_count():
			if skeleton.get_bone_parent(index) >= 0 and skeleton.get_bone_name(index) != &"Hips":
				skeleton.set_bone_pose_position(index, skeleton.get_bone_rest(index).origin)
