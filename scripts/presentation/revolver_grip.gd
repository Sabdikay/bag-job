extends RefCounted
## Finger poses fitted to the revolver's grip and shared by both player views.

const JOINTS: Array[String] = [
	"ThumbMetacarpal", "ThumbProximal", "ThumbDistal",
	"IndexProximal", "IndexIntermediate", "IndexDistal",
	"MiddleProximal", "MiddleIntermediate", "MiddleDistal",
	"RingProximal", "RingIntermediate", "RingDistal",
	"LittleProximal", "LittleIntermediate", "LittleDistal",
]
const RIGHT: Array[Vector3] = [
	Vector3(-20, 8, -1), Vector3(26, -9, -52), Vector3(18, -6, -18),
	Vector3(23, 0, -18), Vector3(-19, 2, -5), Vector3(-1, -1, 3),
	Vector3(-42, 34, -37), Vector3(-58, -33, 2), Vector3(-1, 0, -5),
	Vector3(-53, 35, -34), Vector3(-46, -19, -13), Vector3(-6, 0, -5),
	Vector3(-77, 18, -20), Vector3(-13, -6, -18), Vector3(-8, 0, -2),
]
const LEFT: Array[Vector3] = [
	Vector3(0, 11, 14), Vector3(12, 2, 1), Vector3(2, -2, -11),
	Vector3(-33, 5, 16), Vector3(-33, -11, 8), Vector3(5, 0, -1),
	Vector3(-32, 16, 0), Vector3(-36, -2, 2), Vector3(3, 0, -1),
	Vector3(-41, 19, -4), Vector3(-38, -6, 4), Vector3(2, 0, 0),
	Vector3(-70, 1, 15), Vector3(-11, 1, -2), Vector3(-2, 0, -1),
]


static func apply(skeleton: Skeleton3D, reload_time: float, reload_weight: float) -> void:
	var loader := smoothstep(0.84, 1.12, reload_time) * (1.0 - smoothstep(1.60, 1.85, reload_time))
	for joint: int in JOINTS.size():
		_set_joint(skeleton, "Right" + JOINTS[joint], RIGHT[joint])
		var support := LEFT[joint]
		if joint < 3:
			support.z += 10.0 * loader * reload_weight
		else:
			support.x += lerpf(23.0, -14.0, loader) * reload_weight
		_set_joint(skeleton, "Left" + JOINTS[joint], support)


static func _set_joint(skeleton: Skeleton3D, name: String, degrees: Vector3) -> void:
	var index := skeleton.find_bone(name)
	var rest := skeleton.get_bone_rest(index)
	skeleton.set_bone_pose_rotation(index, rest.basis.get_rotation_quaternion() * Quaternion.from_euler(degrees * PI / 180.0))
	skeleton.set_bone_pose_position(index, rest.origin)
