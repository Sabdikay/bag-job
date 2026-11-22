extends SkeletonModifier3D
## Blend a relaxed cigar pinch from the fresh animation pose each frame.

var grip: float = 0.0
var hand_side: String = "Right"


func _process_modification() -> void:
	if grip <= 0.001:
		return
	var skeleton := get_skeleton()
	for finger: String in ["Thumb", "Index", "Middle", "Ring", "Little"]:
		var segments: Array[String] = ["Proximal", "Intermediate", "Distal"]
		if finger == "Thumb":
			segments = ["Metacarpal", "Proximal", "Distal"]
		for segment: int in 3:
			var bone := skeleton.find_bone("%s%s%s" % [hand_side, finger, segments[segment]])
			if bone < 0:
				continue
			var curls := PackedFloat32Array([0.12, 0.42, 0.34]) if finger in ["Index", "Middle"] else PackedFloat32Array([0.55, 0.72, 0.58])
			var curl: float = curls[segment]
			if finger == "Thumb":
				curl = [0.18, 0.42, 0.32][segment]
			var spread: float = 0.04 if finger == "Index" else (-0.04 if finger == "Middle" else 0.0)
			var source := skeleton.get_bone_pose_rotation(bone)
			var offset := Quaternion.from_euler(Vector3(-curl, 0, spread if segment == 0 else 0.0))
			var target := source * offset
			skeleton.set_bone_pose_rotation(bone, source.slerp(target, grip))


static func wrist_pose(prop_pose: Transform3D, left: bool = false) -> Transform3D:
	var fingers := -prop_pose.basis.z.normalized()
	var palm := prop_pose.basis.y.normalized()
	var across := fingers.cross(palm).normalized()
	var wrist_basis := Basis(across, fingers, palm).orthonormalized()
	if left:
		wrist_basis = wrist_basis.rotated(fingers, PI)
	return Transform3D(wrist_basis, prop_pose * Vector3(0, 0.025, 0.045))
