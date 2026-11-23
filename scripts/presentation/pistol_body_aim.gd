class_name PistolBodyAim
extends SkeletonModifier3D
## Steers the full-body grip after the authored locomotion pose is evaluated.

const RevolverGrip := preload("res://scripts/presentation/revolver_grip.gd")
const MIN_PITCH := deg_to_rad(-52.0)
const MAX_PITCH := deg_to_rad(65.0)
const MAX_YAW := deg_to_rad(24.0)
# CoolGuy faces +Z. The trigger hand sits just in front of the sternum,
# with the fore-end crossing the chest toward the support hand.
const CHEST_GRIP := Vector3(-0.085, -0.005, 0.165)
const CHEST_BORE := Vector3(0.95, -0.11, 0.29)
const PISTOL_SPRINT_GRIP := Vector3(-0.08, -0.09, 0.155)
const RIFLE_SPRINT_GRIP := Vector3(-0.14, -0.07, 0.16)
const PISTOL_SPRINT_BORE := Vector3(0.46, -0.58, 0.67)
const RIFLE_SPRINT_BORE := Vector3(0.75, -0.47, 0.46)

var aim_direction := Vector3.FORWARD
var pullback := 0.0
var sprint_weight := 0.0
var rifle := false

var _left_shoulder: int
var _right_shoulder: int
var _right_hand: int
var _left_hand: int
var _chest: int
var _weapon_in_hand: Transform3D
var _revolver: CartoonRevolver
var _rifle_support: Marker3D


func setup(attachment: BoneAttachment3D) -> void:
	var skeleton := get_skeleton()
	_left_shoulder = skeleton.find_bone(&"LeftShoulder")
	_right_shoulder = skeleton.find_bone(&"RightShoulder")
	_right_hand = skeleton.find_bone(attachment.bone_name)
	_left_hand = skeleton.find_bone(&"LeftHand")
	_chest = skeleton.find_bone(&"Chest")
	_weapon_in_hand = (attachment.get_child(0) as Node3D).transform


func setup_revolver(model: CartoonRevolver) -> void:
	_revolver = model
	_weapon_in_hand = model.held_transform(model.right_grip.transform)
	model.transform = _weapon_in_hand


func setup_rifle_support(model: Node3D) -> void:
	_rifle_support = model.get_node("LeftHandGrip") as Marker3D


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	var left := skeleton.get_bone_global_pose(_left_shoulder)
	var right := skeleton.get_bone_global_pose(_right_shoulder)
	var weapon := skeleton.get_bone_global_pose(_right_hand) * _weapon_in_hand
	var target := (skeleton.global_basis.inverse() * aim_direction).normalized()
	var turn := Basis(Quaternion(-weapon.basis.z.normalized(), _limit_direction(target)))
	var tuck := maxf(pullback, sprint_weight)
	turn = turn.slerp(Basis.IDENTITY, tuck)
	# A shared pivot preserves the relative transform of both hands and the pistol.
	var pivot := (left.origin + right.origin) * 0.5
	var shoulder_turn := Transform3D(turn, pivot - turn * pivot)
	skeleton.set_bone_global_pose(_left_shoulder, shoulder_turn * left)
	skeleton.set_bone_global_pose(_right_shoulder, shoulder_turn * right)
	if tuck > 0.0001:
		var trigger := skeleton.get_bone_global_pose(_right_hand)
		var support := skeleton.get_bone_global_pose(_left_hand)
		var bore := -(trigger.basis * _weapon_in_hand.basis).z.normalized()
		var carry_bore := RIFLE_SPRINT_BORE if rifle else PISTOL_SPRINT_BORE
		var carry_grip := RIFLE_SPRINT_GRIP if rifle else PISTOL_SPRINT_GRIP
		var fold_bore := CHEST_BORE.normalized().slerp(carry_bore.normalized(), sprint_weight)
		var fold := Basis(Quaternion.IDENTITY.slerp(Quaternion(bore, fold_bore), tuck))
		var chest_target := skeleton.get_bone_global_pose(_chest).origin + CHEST_GRIP.lerp(carry_grip, sprint_weight)
		var grip := trigger.origin.lerp(chest_target, tuck)
		var grip_motion := Transform3D(fold, grip - fold * trigger.origin)
		_fold_arm(skeleton, _right_hand, grip_motion * trigger, -1.0, tuck)
		_fold_arm(skeleton, _left_hand, grip_motion * support, 1.0, tuck)
	if _revolver != null:
		_fit_revolver(skeleton, tuck)
	elif _rifle_support != null:
		_fit_rifle_support(skeleton, tuck)


func _fit_rifle_support(skeleton: Skeleton3D, tuck: float) -> void:
	var right := skeleton.get_bone_global_pose(_right_hand)
	var support := _weapon_in_hand * _rifle_support.transform
	var correction := _support_reach_correction(skeleton, (right * support).origin)
	if not correction.is_zero_approx():
		right.origin += correction
		_fold_arm(skeleton, _right_hand, right, -1.0, tuck)
		right = skeleton.get_bone_global_pose(_right_hand)
	_fold_arm(skeleton, _left_hand, (right * support).orthonormalized(), 1.0, tuck)


func _fit_revolver(skeleton: Skeleton3D, tuck: float) -> void:
	var right := skeleton.get_bone_global_pose(_right_hand)
	var right_grip := _revolver.wrist_in_model(false)
	var weapon := right * _weapon_in_hand
	var target := (weapon * right_grip).orthonormalized()
	var support := _revolver.left_grip.transform.interpolate_with(
		_revolver.wrist_in_model(true), _revolver.reload_hand_weight())
	# Bring the gun toward the body when the reload takes the support wrist past its reach.
	target.origin += _support_reach_correction(skeleton, (weapon * support).origin)
	if not right.is_equal_approx(target):
		_fold_arm(skeleton, _right_hand, target, -1.0, tuck)
	# Mount to the solved wrist so recoil and reload keep contact with the palm.
	_revolver.transform = _revolver.held_transform(right_grip)
	weapon = skeleton.get_bone_global_pose(_right_hand) * _revolver.transform
	_fold_arm(skeleton, _left_hand, (weapon * support).orthonormalized(), 1.0, tuck)
	RevolverGrip.apply(skeleton, _revolver.elapsed, _revolver.reload_hand_weight())


func _support_reach_correction(skeleton: Skeleton3D, grip: Vector3) -> Vector3:
	var forearm := skeleton.get_bone_parent(_left_hand)
	var shoulder := skeleton.get_bone_global_pose(skeleton.get_bone_parent(forearm)).origin
	var reach := skeleton.get_bone_pose_position(forearm).length() + skeleton.get_bone_pose_position(_left_hand).length() - 0.01
	var span := grip - shoulder
	return span.limit_length(reach) - span


func _fold_arm(skeleton: Skeleton3D, hand_idx: int, goal: Transform3D, side: float, tuck: float) -> void:
	var lower_idx := skeleton.get_bone_parent(hand_idx)
	var upper_idx := skeleton.get_bone_parent(lower_idx)
	var upper := skeleton.get_bone_global_pose(upper_idx)
	var lower := skeleton.get_bone_global_pose(lower_idx)
	var hand := skeleton.get_bone_global_pose(hand_idx)
	var upper_link := lower.origin - upper.origin
	var forearm := hand.origin - lower.origin
	var a := upper_link.length()
	var b := forearm.length()
	var reach := goal.origin - upper.origin
	var axis := reach.normalized()
	var distance := clampf(reach.length(), absf(a - b) + 0.001, a + b - 0.001)
	var along := (a * a - b * b + distance * distance) / (2.0 * distance)
	# Keep the elbow on the authored side while folding it down beside the ribs.
	var ribs := Vector3(side * 0.18, -1.0, -0.12).slide(axis).normalized()
	var bend := upper_link.slide(axis).normalized().lerp(ribs, tuck).normalized()
	var elbow := upper.origin + along * axis + sqrt(maxf(0.0, a * a - along * along)) * bend
	upper.basis = Basis(Quaternion(upper_link.normalized(), (elbow - upper.origin).normalized())) * upper.basis
	skeleton.set_bone_global_pose(upper_idx, upper)
	lower = skeleton.get_bone_global_pose(lower_idx)
	hand = skeleton.get_bone_global_pose(hand_idx)
	var wrist := upper.origin + axis * distance
	lower.basis = Basis(Quaternion((hand.origin - lower.origin).normalized(), (wrist - lower.origin).normalized())) * lower.basis
	skeleton.set_bone_global_pose(lower_idx, lower)
	hand = skeleton.get_bone_global_pose(hand_idx)
	hand.basis = goal.basis
	skeleton.set_bone_global_pose(hand_idx, hand)


func _limit_direction(target: Vector3) -> Vector3:
	# CoolGuy faces local +Z. Limit the arms before they reach the head or torso.
	var pitch := clampf(asin(clampf(target.y, -1.0, 1.0)), MIN_PITCH, MAX_PITCH)
	var horizontal := cos(pitch)
	var yaw := clampf(asin(clampf(target.x / horizontal, -1.0, 1.0)), -MAX_YAW, MAX_YAW)
	return Vector3(sin(yaw) * horizontal, sin(pitch), cos(yaw) * horizontal)
