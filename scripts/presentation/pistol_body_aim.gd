class_name PistolBodyAim
extends SkeletonModifier3D
## Steers the full-body grip after the authored locomotion pose is evaluated.

const MIN_PITCH := deg_to_rad(-52.0)
const MAX_PITCH := deg_to_rad(65.0)
const MAX_YAW := deg_to_rad(24.0)

var aim_direction := Vector3.FORWARD

var _left_shoulder: int
var _right_shoulder: int
var _right_hand: int
var _pistol_in_hand: Transform3D


func setup(pistol: BoneAttachment3D) -> void:
	var skeleton := get_skeleton()
	_left_shoulder = skeleton.find_bone(&"LeftShoulder")
	_right_shoulder = skeleton.find_bone(&"RightShoulder")
	_right_hand = skeleton.find_bone(pistol.bone_name)
	_pistol_in_hand = (pistol.get_node("CartoonPistol") as Node3D).transform


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	var left := skeleton.get_bone_global_pose(_left_shoulder)
	var right := skeleton.get_bone_global_pose(_right_shoulder)
	var pistol := skeleton.get_bone_global_pose(_right_hand) * _pistol_in_hand
	var target := (skeleton.global_basis.inverse() * aim_direction).normalized()
	var turn := Basis(Quaternion(-pistol.basis.z.normalized(), _limit_direction(target)))
	# A shared pivot preserves the relative transform of both hands and the pistol.
	var pivot := (left.origin + right.origin) * 0.5
	var shoulder_turn := Transform3D(turn, pivot - turn * pivot)
	skeleton.set_bone_global_pose(_left_shoulder, shoulder_turn * left)
	skeleton.set_bone_global_pose(_right_shoulder, shoulder_turn * right)


func _limit_direction(target: Vector3) -> Vector3:
	# CoolGuy faces local +Z. Limit the arms before they reach the head or torso.
	var pitch := clampf(asin(clampf(target.y, -1.0, 1.0)), MIN_PITCH, MAX_PITCH)
	var horizontal := cos(pitch)
	var yaw := clampf(asin(clampf(target.x / horizontal, -1.0, 1.0)), -MAX_YAW, MAX_YAW)
	return Vector3(sin(yaw) * horizontal, sin(pitch), cos(yaw) * horizontal)
