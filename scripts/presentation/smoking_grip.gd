extends SkeletonModifier3D
## Blend a relaxed cigar pinch from the fresh animation pose each frame.

var grip: float = 0.0
var hand_side: String = "Right"


func _process_modification() -> void:
	apply_pinch(get_skeleton(), hand_side, grip)


static func apply_pinch(skeleton: Skeleton3D, side: String, weight: float, from_rest: bool = false) -> void:
	if weight <= 0.001:
		return
	for finger: String in ["Thumb", "Index", "Middle", "Ring", "Little"]:
		var segments: Array[String] = ["Proximal", "Intermediate", "Distal"]
		if finger == "Thumb":
			segments = ["Metacarpal", "Proximal", "Distal"]
		for segment: int in 3:
			var bone := skeleton.find_bone("%s%s%s" % [side, finger, segments[segment]])
			if bone < 0:
				continue
			var curls := PackedFloat32Array([0.12, 0.42, 0.34]) if finger in ["Index", "Middle"] else PackedFloat32Array([0.55, 0.72, 0.58])
			var curl: float = curls[segment]
			if finger == "Thumb":
				curl = [0.18, 0.42, 0.32][segment]
			var spread: float = 0.04 if finger == "Index" else (-0.04 if finger == "Middle" else 0.0)
			var source := skeleton.get_bone_pose_rotation(bone)
			var offset := Quaternion.from_euler(Vector3(-curl, 0, spread if segment == 0 else 0.0))
			var base := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() if from_rest else source
			skeleton.set_bone_pose_rotation(bone, source.slerp(base * offset, weight))
			if from_rest:
				var finger_origin := skeleton.get_bone_pose_position(bone)
				skeleton.set_bone_pose_position(bone, finger_origin.lerp(skeleton.get_bone_rest(bone).origin, weight))


static func wrist_pose(prop_pose: Transform3D, left: bool = false, stem_length: float = 0.10) -> Transform3D:
	var side := 1.0 if left else -1.0
	var wrist := Basis(Vector3.RIGHT * side, Vector3.FORWARD, Vector3.UP * side)
	var offset := Vector3(-0.032, 0.060, 0.100)
	if left:
		# Centre the stem between the posed index and middle fingers on both player rigs.
		offset = Vector3(-0.017, minf(0.026, stem_length * 0.48) - 0.008, 0.098)
	return prop_pose * Transform3D(wrist, offset)


static func ease_range(start: float, finish: float, value: float) -> float:
	var t := clampf(inverse_lerp(start, finish, value), 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
