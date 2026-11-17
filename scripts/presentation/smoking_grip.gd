extends SkeletonModifier3D
## Blend a relaxed cigar pinch from the fresh animation pose each frame.

var grip: float = 0.0


func _process_modification() -> void:
	if grip <= 0.001:
		return
	var skeleton := get_skeleton()
	for finger: String in ["Thumb", "Index", "Middle", "Ring", "Little"]:
		var segments: Array[String] = ["Proximal", "Intermediate", "Distal"]
		if finger == "Thumb":
			segments = ["Metacarpal", "Proximal", "Distal"]
		for segment: int in 3:
			var bone := skeleton.find_bone("Right%s%s" % [finger, segments[segment]])
			if bone < 0:
				continue
			var curl: float = 0.45 if finger in ["Index", "Middle"] else 0.85
			if finger == "Thumb":
				curl = 0.5
			var target := Quaternion(Vector3.RIGHT, curl)
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(target, grip))
