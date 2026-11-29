class_name PistolBodyAim
extends SkeletonModifier3D
## Steers the full-body grip after the authored locomotion pose is evaluated.

const MIN_PITCH := deg_to_rad(-52.0)
const MAX_PITCH := deg_to_rad(65.0)
const MAX_YAW := deg_to_rad(24.0)
# CoolGuy faces +Z. The trigger hand sits just in front of the sternum,
# with the fore-end crossing the chest toward the support hand.
const CHEST_GRIP := Vector3(-0.085, -0.005, 0.165)
const CHEST_BORE := Vector3(0.95, -0.11, 0.29)
const BERETTA_GRIP := preload("res://assets/weapons/beretta_92fs/grip.gd")
const DESERT_EAGLE_GRIP := preload("res://assets/weapons/desert_eagle/grip.gd")
const HK416_POSE := preload("res://assets/weapons/hk416/grip_pose.gd")
const AK103_BODY_GRIP := preload("res://assets/weapons/ak103/body_grip.gd")

var aim_direction := Vector3.FORWARD
var neutral_aim_direction := Vector3.BACK
var pullback := 0.0
var use_beretta_grip: bool = false
var use_desert_eagle_grip: bool = false
var desert_eagle_walking: bool = false
var use_m1911_grip: bool = false
var use_hk416_grip: bool = false
var support_grip_model: Node3D

var _left_shoulder: int
var _right_shoulder: int
var _right_hand: int
var _right_index: int
var _left_hand: int
var _chest: int
var _upper_chest: int
var _weapon_in_hand: Transform3D


func setup(attachment: BoneAttachment3D) -> void:
	var skeleton := get_skeleton()
	_left_shoulder = skeleton.find_bone(&"LeftShoulder")
	_right_shoulder = skeleton.find_bone(&"RightShoulder")
	_right_hand = skeleton.find_bone(attachment.bone_name)
	_right_index = skeleton.find_bone(&"RightIndexProximal")
	_left_hand = skeleton.find_bone(&"LeftHand")
	_chest = skeleton.find_bone(&"Chest")
	_upper_chest = skeleton.find_bone(&"UpperChest")
	_weapon_in_hand = (attachment.get_child(0) as Node3D).transform


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	var weapon_in_hand := _weapon_in_hand
	var hand_stop := false
	var ak103 := support_grip_model as AK103Model
	if use_beretta_grip:
		for joint: String in BERETTA_GRIP.SUPPORT_OFFSETS:
			var index := skeleton.find_bone(joint)
			var offset: Vector3 = BERETTA_GRIP.SUPPORT_OFFSETS[joint]
			skeleton.set_bone_pose_position(index, skeleton.get_bone_pose(index) * offset)
		for joint: String in BERETTA_GRIP.FINGER_OFFSETS:
			var index := skeleton.find_bone(joint)
			skeleton.set_bone_pose(index, skeleton.get_bone_pose(index) * BERETTA_GRIP.FINGER_OFFSETS[joint])
	if use_desert_eagle_grip:
		weapon_in_hand = DESERT_EAGLE_GRIP.WEAPON_IN_HAND
		if desert_eagle_walking:
			_pose_desert_eagle_arm(skeleton, _left_shoulder)
			_pose_desert_eagle_arm(skeleton, _right_shoulder)
	if ak103 != null:
		weapon_in_hand = ak103.body_mount_transform
	elif support_grip_model != null:
		weapon_in_hand = support_grip_model.transform
	if support_grip_model is SCARLModel:
		var thumb := skeleton.find_bone(&"RightThumbMetacarpal")
		skeleton.set_bone_pose_rotation(thumb, skeleton.get_bone_pose_rotation(thumb) * SCARLModel.THUMB_WRAP)
	if support_grip_model is SMGModel and support_grip_model.module_mask & HK416Model.Module.FOREGRIP:
		for joint: StringName in SMGModel.vertical_grip_fingers:
			skeleton.set_bone_pose(skeleton.find_bone(joint), SMGModel.vertical_grip_fingers[joint])
	if support_grip_model is HK416Model:
		var modules := (support_grip_model as HK416Model).module_mask
		var vertical_grip := bool(modules & HK416Model.Module.FOREGRIP)
		hand_stop = bool(modules & HK416Model.Module.HAND_STOP)
		for joint: StringName in HK416_POSE.OFFSETS:
			var use_offset := vertical_grip if joint.begins_with("Left") else use_hk416_grip
			if use_offset:
				var index := skeleton.find_bone(joint)
				skeleton.set_bone_pose(index, skeleton.get_bone_pose(index) * HK416_POSE.OFFSETS[joint])
		if hand_stop:
			for joint: StringName in HK416_POSE.HAND_STOP_FINGERS:
				skeleton.set_bone_pose(skeleton.find_bone(joint), HK416_POSE.HAND_STOP_FINGERS[joint])
		elif modules & HK416Model.Module.ANGLED_GRIP:
			for joint: StringName in HK416_POSE.ANGLED_FINGERS:
				var index := skeleton.find_bone(joint)
				var bone_rotation := skeleton.get_bone_pose_rotation(index)
				skeleton.set_bone_pose_rotation(index, bone_rotation * HK416_POSE.ANGLED_FINGERS[joint])
	if use_m1911_grip:
		var forearm := skeleton.get_bone_parent(_right_hand)
		skeleton.set_bone_pose_rotation(forearm, skeleton.get_bone_pose_rotation(forearm) * M1911Grip.FOREARM_ROTATION)
		skeleton.set_bone_pose_rotation(_right_hand, skeleton.get_bone_pose_rotation(_right_hand) * M1911Grip.WRIST_ROTATION)
		skeleton.set_bone_pose_rotation(_right_index, skeleton.get_bone_pose_rotation(_right_index) * M1911Grip.INDEX_ROTATION)
		weapon_in_hand = M1911Grip.RIGHT_HAND.inverse()
	var left := skeleton.get_bone_global_pose(_left_shoulder)
	var right := skeleton.get_bone_global_pose(_right_shoulder)
	var weapon := skeleton.get_bone_global_pose(_right_hand) * weapon_in_hand
	var target := (skeleton.global_basis.inverse() * aim_direction).normalized()
	# Apply look as an offset from the Desert Eagle's authored resting direction.
	var neutral := neutral_aim_direction if use_desert_eagle_grip else -weapon.basis.z.normalized()
	var turn := Basis(Quaternion(neutral, _limit_direction(target)))
	turn = turn.slerp(Basis.IDENTITY, pullback)
	# A shared pivot preserves the relative transform of both hands and the pistol.
	var pivot := (left.origin + right.origin) * 0.5
	var shoulder_turn := Transform3D(turn, pivot - turn * pivot)
	var action_model := support_grip_model as AnimatedWeaponModel
	if action_model is Remington870Model and _upper_chest >= 0:
		# Turn the cheek and shoulder with the stock throughout the aim range.
		skeleton.set_bone_global_pose(_upper_chest, shoulder_turn * skeleton.get_bone_global_pose(_upper_chest))
	else:
		skeleton.set_bone_global_pose(_left_shoulder, shoulder_turn * left)
		skeleton.set_bone_global_pose(_right_shoulder, shoulder_turn * right)
	if support_grip_model != null:
		var support_pose := support_grip_model.get_node("LeftHandGrip") as Marker3D
		var grip_pose := support_pose.transform
		if action_model != null:
			grip_pose = action_model.get_support_pose()
			var action_pose := action_model.get_body_pose()
			if not action_pose.is_equal_approx(Transform3D.IDENTITY):
				var hand := skeleton.get_bone_global_pose(_right_hand)
				var target_hand := hand * weapon_in_hand * action_pose * weapon_in_hand.inverse()
				_fold_arm(skeleton, _right_hand, target_hand, -1.0)
		var gun := skeleton.get_bone_global_pose(_right_hand) * weapon_in_hand
		var target_pose := gun * grip_pose
		if hand_stop and use_hk416_grip:
			for joint: StringName in HK416_POSE.HAND_STOP_ARM_FRAMES:
				skeleton.set_bone_global_pose(skeleton.find_bone(joint), gun * HK416_POSE.HAND_STOP_ARM_FRAMES[joint])
			skeleton.set_bone_global_pose(_left_hand, target_pose)
		else:
			_fold_arm(skeleton, _left_hand, target_pose, 1.0)
	if pullback > 0.0001:
		var trigger := skeleton.get_bone_global_pose(_right_hand)
		var support := skeleton.get_bone_global_pose(_left_hand)
		var bore := -(trigger.basis * weapon_in_hand.basis).z.normalized()
		var fold := Basis(Quaternion.IDENTITY.slerp(Quaternion(bore, CHEST_BORE.normalized()), pullback))
		var chest_target := skeleton.get_bone_global_pose(_chest).origin + CHEST_GRIP
		var grip := trigger.origin.lerp(chest_target, pullback)
		var grip_motion := Transform3D(fold, grip - fold * trigger.origin)
		_fold_arm(skeleton, _right_hand, grip_motion * trigger, -1.0)
		_fold_arm(skeleton, _left_hand, grip_motion * support, 1.0)
	if ak103 != null:
		# The authored forearm moves the hand while the weapon follows the solved pose.
		var gun := skeleton.get_bone_global_pose(_right_hand) * weapon_in_hand
		for joint: StringName in AK103_BODY_GRIP.OFFSETS:
			var index := skeleton.find_bone(joint)
			skeleton.set_bone_pose(index, skeleton.get_bone_pose(index) * AK103_BODY_GRIP.OFFSETS[joint])
		ak103.transform = skeleton.get_bone_global_pose(_right_hand).affine_inverse() * gun


func _pose_desert_eagle_arm(skeleton: Skeleton3D, index: int) -> void:
	skeleton.set_bone_pose(index, DESERT_EAGLE_GRIP.bone_pose(skeleton.get_bone_name(index)))
	for child in skeleton.get_bone_children(index):
		_pose_desert_eagle_arm(skeleton, child)


func _fold_arm(skeleton: Skeleton3D, hand_idx: int, goal: Transform3D, side: float) -> void:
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
	var bend := upper_link.slide(axis).normalized().lerp(ribs, pullback).normalized()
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
