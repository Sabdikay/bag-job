extends SkeletonModifier3D
## Apply host poses during the skinning pass, after animation evaluation.

var poses: Dictionary = {}


func _process_modification() -> void:
	var skeleton := get_skeleton()
	for bone_index: int in poses:
		skeleton.set_bone_global_pose(bone_index, poses[bone_index])
