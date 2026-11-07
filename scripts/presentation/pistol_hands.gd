class_name PistolHands
extends Node3D
## Camera-relative arms built from the player's existing skin and meshes.

const ArmMesh := preload("res://scripts/presentation/pistol_arm_mesh.gd")
const FINGER_JOINTS: Array[String] = [
	"ThumbMetacarpal", "ThumbProximal", "ThumbDistal",
	"IndexProximal", "IndexIntermediate", "IndexDistal",
	"MiddleProximal", "MiddleIntermediate", "MiddleDistal",
	"RingProximal", "RingIntermediate", "RingDistal",
	"LittleProximal", "LittleIntermediate", "LittleDistal",
]
const RIGHT_FINGERS: Array[Vector3] = [
	Vector3(0.20, 0, -0.65), Vector3(-0.05, 0, 0.75), Vector3.ZERO,
	Vector3(0.15, 0, 0), Vector3(0.15, 0, 0), Vector3(0.12, 0, 0),
	Vector3(-0.68, 0, 0), Vector3(-0.80, 0, 0), Vector3(-0.55, 0, 0),
	Vector3(-0.75, 0, 0), Vector3(-0.85, 0, 0), Vector3(-0.55, 0, 0),
	Vector3(-0.88, 0, 0), Vector3(-0.93, 0, 0), Vector3(-0.60, 0, 0),
]
const LEFT_FINGERS: Array[Vector3] = [
	Vector3(0.35, 0, 0.40), Vector3(0.05, 0, -0.05), Vector3.ZERO,
	Vector3(-0.55, 0, 0), Vector3(-0.64, 0, 0), Vector3(-0.43, 0, 0),
	Vector3(-0.66, 0, 0), Vector3(-0.78, 0, 0), Vector3(-0.53, 0, 0),
	Vector3(-0.73, 0, 0), Vector3(-0.83, 0, 0), Vector3(-0.55, 0, 0),
	Vector3(-0.80, 0, 0), Vector3(-0.88, 0, 0), Vector3(-0.58, 0, 0),
]

var _skeleton: Skeleton3D
var _body_hands: MeshInstance3D
var _body_sweater: MeshInstance3D
var _right_ik: SkeletonIK3D
var _left_ik: SkeletonIK3D


func setup(source: Skeleton3D, body_hands: MeshInstance3D, body_sweater: MeshInstance3D) -> void:
	_body_hands = body_hands
	_body_sweater = body_sweater
	rotation.y = PI
	_skeleton = Skeleton3D.new()
	_skeleton.name = "Skeleton3D"
	for bone in source.get_bone_count():
		_skeleton.add_bone(source.get_bone_name(bone))
		_skeleton.set_bone_parent(bone, source.get_bone_parent(bone))
		_skeleton.set_bone_rest(bone, source.get_bone_rest(bone))
	_skeleton.reset_bone_poses()
	add_child(_skeleton)
	_add_mesh(body_hands, body_hands.mesh, source)
	_add_mesh(body_sweater, ArmMesh.sleeves(body_sweater, source), source)
	_pose_fingers("Right", RIGHT_FINGERS)
	_pose_fingers("Left", LEFT_FINGERS)
	_right_ik = _add_ik("Right", Vector3(-0.42, 0.78, 0.15))
	_left_ik = _add_ik("Left", Vector3(0.42, 0.78, 0.15))


func set_drawn(drawn: bool) -> void:
	visible = drawn
	var shadow_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if drawn else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_body_hands.cast_shadow = shadow_mode
	_body_sweater.cast_shadow = shadow_mode
	_right_ik.active = drawn
	_left_ik.active = drawn


func follow(weapon: PistolWeapon) -> void:
	var camera := get_parent() as Camera3D
	var center := camera.to_local(weapon.global_position)
	# Keep the sleeves below the view and the two wrists within arm's reach.
	position = Vector3(center.x * 0.68, center.y - 1.18, center.z + 0.30)
	weapon.sync_hand_grips()
	_right_ik.target = weapon.right_hand_grip.global_transform.orthonormalized()
	_left_ik.target = weapon.left_hand_grip.global_transform.orthonormalized()


func _add_mesh(source: MeshInstance3D, mesh: Mesh, source_skeleton: Skeleton3D) -> void:
	var part := MeshInstance3D.new()
	part.name = source.name
	part.mesh = mesh
	part.skin = source.skin
	part.skeleton = NodePath("..")
	part.transform = source_skeleton.global_transform.affine_inverse() * source.global_transform
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skeleton.add_child(part)


func _pose_fingers(side: String, offsets: Array[Vector3]) -> void:
	for joint in FINGER_JOINTS.size():
		var bone := _skeleton.find_bone(side + FINGER_JOINTS[joint])
		var rest := _skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		_skeleton.set_bone_pose_rotation(bone, rest * Quaternion.from_euler(offsets[joint]))


func _add_ik(side: String, elbow_pole: Vector3) -> SkeletonIK3D:
	var ik := SkeletonIK3D.new()
	ik.name = side + "GripIK"
	ik.root_bone = StringName(side + "UpperArm")
	ik.tip_bone = StringName(side + "Hand")
	ik.use_magnet = true
	ik.magnet = elbow_pole
	ik.min_distance = 0.001
	ik.max_iterations = 24
	_skeleton.add_child(ik)
	ik.start()
	return ik
