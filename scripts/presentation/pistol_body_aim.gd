class_name PistolBodyAim
extends SkeletonModifier3D
## Steers the full-body grip after the authored locomotion pose is evaluated.

const RevolverGrip := preload("res://scripts/presentation/revolver_grip.gd")
const ReloadHandoff := preload("res://scripts/presentation/reload_handoff.gd")
const MIN_PITCH := deg_to_rad(-52.0)
const MAX_PITCH := deg_to_rad(65.0)
const MAX_YAW := deg_to_rad(24.0)
# CoolGuy faces +Z. The trigger hand sits just in front of the sternum,
# with the fore-end crossing the chest toward the support hand.
const CHEST_GRIP := Vector3(-0.085, -0.005, 0.165)
const CHEST_BORE := Vector3(0.95, -0.11, 0.29)
const HK416_POSE := preload("res://assets/weapons/hk416/grip_pose.gd")
const AK103_BODY_GRIP := preload("res://assets/weapons/ak103/body_grip.gd")
const PISTOL_SPRINT_GRIP := Vector3(-0.08, -0.09, 0.155)
const RIFLE_SPRINT_GRIP := Vector3(-0.14, -0.07, 0.16)
const PISTOL_SPRINT_BORE := Vector3(0.46, -0.58, 0.67)
const RIFLE_SPRINT_BORE := Vector3(0.75, -0.47, 0.46)

var aim_direction := Vector3.FORWARD
var neutral_aim_direction := Vector3.BACK
var pullback := 0.0
var sidearm: SidearmAction
var sidearm_empty_reload := false
var use_hk416_grip: bool = false
var authored_avatar: AnimatedPlayerVisual
var weapon_kind := PistolWeapon.Kind.PISTOL
var draw_weight := 1.0
var support_grip_model: Node3D
var sprint_weight := 0.0
var rifle := false
var ads_weight := 0.0
var reload_time := -1.0
var shot_age := 1.0
var _fire_brace := 0.0

var _left_shoulder: int
var _right_shoulder: int
var _right_hand: int
var _right_index: int
var _left_hand: int
var _chest: int
var _upper_chest: int
var _head: int
var _weapon_in_hand: Transform3D
var _revolver: CartoonRevolver
var _revolver_mount: Node3D
var _pistol: CartoonPistol
var _glock_mount: Node3D
var _glock_in_hand := Transform3D.IDENTITY
var _pistol_rig: Skeleton3D
var _magazine_bone := -1
var _pistol_magazine: Node3D
var _pistol_magazine_rest: Transform3D
var _magazine_handoff := ReloadHandoff.new()
var _support: Marker3D
var _rifle_magazine: Node3D
var _rifle_magazine_rest: Vector3
var _rifle_magazine_visual: Node3D
var _rifle_flash: AR15MuzzleFlash
var _world_sidearm: SidearmAction


func setup(attachment: BoneAttachment3D, model: Node3D = null) -> void:
	var skeleton := get_skeleton()
	_left_shoulder = skeleton.find_bone(&"LeftShoulder")
	_right_shoulder = skeleton.find_bone(&"RightShoulder")
	_right_hand = skeleton.find_bone(attachment.bone_name)
	_right_index = skeleton.find_bone(&"RightIndexProximal")
	_left_hand = skeleton.find_bone(&"LeftHand")
	_chest = skeleton.find_bone(&"Chest")
	_upper_chest = skeleton.find_bone(&"UpperChest")
	_head = skeleton.find_bone(&"Head")
	var weapon := model if model != null else attachment.get_child(0) as Node3D
	_weapon_in_hand = weapon.transform if weapon.get_parent() == attachment else attachment.global_transform.affine_inverse() * weapon.global_transform
	_pistol = weapon as CartoonPistol
	if _pistol != null:
		_support = _pistol.get_node("LeftHandGrip") as Marker3D
		_pistol_rig = _pistol.find_child("Skeleton3D", true, false) as Skeleton3D
		_magazine_bone = _pistol_rig.find_bone(&"Magazine")
		_pistol_magazine = _pistol.find_child("PistolMagazine", true, false) as Node3D
		_pistol_magazine_rest = _pistol_magazine.transform


func setup_world_pistol(attachment: BoneAttachment3D, weapon: PistolWeapon) -> void:
	setup(attachment, weapon)
	_support = weapon.left_hand_grip
	_world_sidearm = weapon.pistol as SidearmAction


func setup_glock(model: CartoonPistol, mount: Node3D) -> void:
	_pistol = model
	_glock_mount = mount
	_glock_in_hand = mount.transform
	_support = model.get_node_or_null(^"LeftHandGrip") as Marker3D
	_pistol_rig = model.find_child("Skeleton3D", true, false) as Skeleton3D
	if _pistol_rig != null:
		_magazine_bone = _pistol_rig.find_bone(&"Magazine")
	_pistol_magazine = model.find_child("PistolMagazine", true, false) as Node3D
	if _pistol_magazine != null:
		_pistol_magazine_rest = _pistol_magazine.transform


func _shared_weapon_in_hand() -> Transform3D:
	return _glock_in_hand if is_instance_valid(_glock_mount) and _glock_mount.visible else _weapon_in_hand


func setup_revolver(model: CartoonRevolver, mount: Node3D = null) -> void:
	_revolver = model
	_revolver_mount = mount if mount != null else model
	_weapon_in_hand = model.held_transform(model.right_grip.transform)
	_revolver_mount.transform = _weapon_in_hand


func setup_rifle_support(model: Node3D) -> void:
	_support = model.get_node("LeftHandGrip") as Marker3D
	_rifle_magazine = model.get_node_or_null(^"Model/MagazinePivot") as Node3D
	if _rifle_magazine == null:
		return
	_rifle_magazine_rest = _rifle_magazine.position
	_rifle_magazine_visual = model.get_node("MagazineVisual") as Node3D
	_rifle_flash = AR15MuzzleFlash.new()
	_rifle_flash.light_enabled = false # The local weapon already lights its surroundings.
	model.get_node("Muzzle").add_child(_rifle_flash)


func sample_weapon(reload_elapsed: float, fire_elapsed: float, capacity: int = AR15Weapon.MAGAZINE_SIZE) -> void:
	var fired := fire_elapsed < shot_age
	reload_time = reload_elapsed
	shot_age = fire_elapsed
	if _pistol != null and _pistol.display_only:
		if reload_elapsed >= 0.0:
			_pistol.sample_pose(&"Reload", reload_elapsed)
		elif fire_elapsed < 0.13:
			_pistol.sample_pose(&"Shoot", CartoonPistol.SHOT_TIME + fire_elapsed)
		elif _pistol.anim.current_animation != &"Idle":
			_pistol.sample_pose(&"Idle", 0.0)
	if _rifle_magazine != null:
		_rifle_magazine.position = _rifle_magazine_rest + Vector3.DOWN * AR15Weapon.magazine_drop(reload_elapsed)
		_rifle_magazine_visual.set_round_count(0 if reload_elapsed >= ReloadHandoff.RIFLE.x and reload_elapsed < ReloadHandoff.RIFLE.y
			else capacity)
		if fired:
			_rifle_flash.burst()


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if is_instance_valid(_world_sidearm):
		_fit_world_grip(skeleton)
		return
	var retarget_fingers := authored_avatar != null
	if retarget_fingers:
		authored_avatar.match_weapon_arms(skeleton, weapon_kind, draw_weight)
	var brace := 1.0 - smoothstep(0.13, 0.30, shot_age)
	_fire_brace = move_toward(_fire_brace, brace, delta * 24.0)
	if is_instance_valid(sidearm):
		_fit_animated_sidearm(skeleton)
		return
	var weapon_in_hand := _shared_weapon_in_hand()
	var hand_stop := false
	var ak103 := support_grip_model as AK103Model
	if retarget_fingers and support_grip_model != null:
		PistolHands.apply_rifle_fingers(skeleton, weapon_kind, true)
	if ak103 != null:
		weapon_in_hand = ak103.body_mount_transform
		for joint: StringName in AK103_BODY_GRIP.OFFSETS:
			var index := skeleton.find_bone(joint)
			skeleton.set_bone_pose(index, skeleton.get_bone_pose(index) * AK103_BODY_GRIP.OFFSETS[joint])
	elif support_grip_model != null:
		weapon_in_hand = support_grip_model.transform
	if support_grip_model is SCARLModel:
		var thumb := skeleton.find_bone(&"RightThumbMetacarpal")
		skeleton.set_bone_pose_rotation(thumb, skeleton.get_bone_pose_rotation(thumb) * SCARLModel.THUMB_WRAP)
	if support_grip_model is SMGModel and support_grip_model.module_mask & HK416Model.Module.FOREGRIP:
		for joint: StringName in SMGModel.vertical_grip_fingers:
			var index := skeleton.find_bone(joint)
			var finger_pose: Transform3D = SMGModel.vertical_grip_fingers[joint]
			skeleton.set_bone_pose(index, PistolHands.retarget_grip_pose(skeleton, index, finger_pose) if retarget_fingers else finger_pose)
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
				var index := skeleton.find_bone(joint)
				var finger_pose: Transform3D = HK416_POSE.HAND_STOP_FINGERS[joint]
				skeleton.set_bone_pose(index, PistolHands.retarget_grip_pose(skeleton, index, finger_pose) if retarget_fingers else finger_pose)
		elif modules & HK416Model.Module.ANGLED_GRIP:
			for joint: StringName in HK416_POSE.ANGLED_FINGERS:
				var index := skeleton.find_bone(joint)
				var bone_rotation := skeleton.get_bone_pose_rotation(index)
				skeleton.set_bone_pose_rotation(index, bone_rotation * HK416_POSE.ANGLED_FINGERS[joint])
	var left := skeleton.get_bone_global_pose(_left_shoulder)
	var right := skeleton.get_bone_global_pose(_right_shoulder)
	var weapon := skeleton.get_bone_global_pose(_right_hand) * weapon_in_hand
	var target := (skeleton.global_basis.inverse() * aim_direction).normalized()
	if _revolver != null or (_support != null and support_grip_model == null):
		_fit_shared_grip(skeleton, left, right, weapon, target)
		return
	# Steer and recoil from the authored hold before fitting the support hand.
	var neutral := -weapon.basis.z.normalized()
	var aim_bore := _limit_direction(target)
	var recoil := _shot_kick()
	var hip_raise := _hip_fire_raise()
	var turn := Basis(Vector3.RIGHT, -0.10 * recoil) * Basis(Quaternion(neutral, aim_bore))
	turn = turn.slerp(Basis.IDENTITY, pullback)
	# A shared pivot preserves the relative transform of both hands and the pistol.
	var pivot := (left.origin + right.origin) * 0.5
	var shoulder_turn := Transform3D(turn, pivot - turn * pivot)
	var action_model := support_grip_model as AnimatedWeaponModel
	if action_model is Remington870Model and _upper_chest >= 0 and authored_avatar == null:
		# Turn the cheek and shoulder with the stock throughout the aim range.
		skeleton.set_bone_global_pose(_upper_chest, shoulder_turn * skeleton.get_bone_global_pose(_upper_chest))
	else:
		skeleton.set_bone_global_pose(_left_shoulder, shoulder_turn * left)
		skeleton.set_bone_global_pose(_right_shoulder, shoulder_turn * right)
	if support_grip_model != null:
		var support_pose := support_grip_model.get_node("LeftHandGrip") as Marker3D
		var grip_pose := support_pose.transform
		var stock: Marker3D
		if action_model != null:
			var action_pose := action_model.get_body_pose()
			var hand := skeleton.get_bone_global_pose(_right_hand)
			var target_hand := hand * weapon_in_hand * action_pose * weapon_in_hand.inverse()
			stock = action_model.get_node_or_null(^"StockHeel") as Marker3D
			if stock != null:
				var upper := skeleton.get_bone_parent(skeleton.get_bone_parent(_right_hand))
				var shoulder := skeleton.get_bone_global_pose(upper).origin
				var relaxed := 1.0 - ads_weight - hip_raise
				var bore := _limit_direction((target + Vector3.DOWN * (0.12 * relaxed)).normalized())
				# At the hip the stock crosses inward. This brings a long
				# fore-end to the left arm without rotating the wrist over it.
				var hip_angle := 0.76 if action_model is Remington870Model or action_model is AA12Model else 0.46
				var hip_turn := Basis(Vector3.UP, hip_angle * relaxed)
				var firing_bore := Basis(Vector3.RIGHT, -0.10 * recoil) * hip_turn * bore
				var gun_basis := Basis.looking_at(firing_bore) * action_pose.basis
				var heel := shoulder + Vector3(0.085, -0.045, 0.015) + action_pose.origin
				heel -= bore * (0.024 * recoil)
				var shoulder_pose := Transform3D(gun_basis, heel - gun_basis * stock.position)
				target_hand = shoulder_pose * weapon_in_hand.affine_inverse()
			else:
				var sight_height := skeleton.get_bone_global_pose(_head).origin.y - 0.16
				target_hand.origin.y = lerpf(target_hand.origin.y, sight_height, hip_raise)
				target_hand.origin -= aim_bore * (0.024 * recoil)
			if stock != null or hip_raise > 0.0 or recoil > 0.0 or not action_pose.is_equal_approx(Transform3D.IDENTITY):
				_fold_arm(skeleton, _right_hand, target_hand, -1.0, 0.70)
		var gun := skeleton.get_bone_global_pose(_right_hand) * weapon_in_hand
		if action_model != null:
			var gun_world := skeleton.global_transform * gun
			var belt := ReloadHandoff.pocket(skeleton)
			grip_pose = action_model.fit_support_pose(gun_world, belt)
			if action_model is SMGModel or (action_model is HK416Model and use_hk416_grip):
				var hand_offset := Vector3(-0.045, -0.045, 0.025)
				var travel := 0.14
				if action_model is VectorModel:
					hand_offset = Vector3(-0.030, -0.025, 0.019)
					travel = 0.108
				elif action_model is SMGModel:
					hand_offset = Vector3(-0.031, -0.089, -0.014)
					travel = 0.134
				elif action_model.module_mask & HK416Model.Module.EXTENDED_MAGAZINE:
					hand_offset += Vector3(0, -0.025, 0.004)
				var loading := action_model.fit_box_magazine(gun_world, belt, reload_time, travel, hand_offset)
				grip_pose = grip_pose.interpolate_with(loading, AnimatedWeaponModel.box_reload_weight(reload_time))
		var target_pose := gun * grip_pose
		# A longer fore-end or a magazine at the belt may be beyond the
		# support arm's reach. Move both grips together instead of stretching it.
		var shift_limit := 0.075 if stock != null and reload_time < 0.0 else 0.18
		var correction := _support_reach_correction(skeleton, target_pose.origin).limit_length(shift_limit)
		if not correction.is_zero_approx():
			var trigger := skeleton.get_bone_global_pose(_right_hand)
			trigger.origin += correction
			_fold_arm(skeleton, _right_hand, trigger, -1.0, 0.7)
			gun = skeleton.get_bone_global_pose(_right_hand) * weapon_in_hand
			if action_model is AK103Model or action_model is SCARLModel or action_model is AA12Model:
				grip_pose = action_model.fit_support_pose(skeleton.global_transform * gun, ReloadHandoff.pocket(skeleton))
			target_pose = gun * grip_pose
		if hand_stop and use_hk416_grip and not retarget_fingers and AnimatedWeaponModel.box_reload_weight(reload_time) <= 0.0:
			for joint: StringName in HK416_POSE.HAND_STOP_ARM_FRAMES:
				skeleton.set_bone_global_pose(skeleton.find_bone(joint), gun * HK416_POSE.HAND_STOP_ARM_FRAMES[joint])
			skeleton.set_bone_global_pose(_left_hand, target_pose)
		else:
			var shortfall := _support_reach_correction(skeleton, target_pose.origin)
			if not shortfall.is_zero_approx():
				# Protract the support shoulder during the farther part of the reach.
				var clavicle := skeleton.get_bone_global_pose(_left_shoulder)
				clavicle.origin -= shortfall.limit_length(0.10)
				skeleton.set_bone_global_pose(_left_shoulder, clavicle)
			_fold_arm(skeleton, _left_hand, target_pose, 1.0, 0.70)
	var tuck := maxf(pullback, sprint_weight)
	if tuck > 0.0001:
		var trigger := skeleton.get_bone_global_pose(_right_hand)
		var support := skeleton.get_bone_global_pose(_left_hand)
		var bore := -(trigger.basis * weapon_in_hand.basis).z.normalized()
		var carry_bore := RIFLE_SPRINT_BORE if rifle else PISTOL_SPRINT_BORE
		var carry_grip := RIFLE_SPRINT_GRIP if rifle else PISTOL_SPRINT_GRIP
		var fold_bore := CHEST_BORE.normalized().slerp(carry_bore.normalized(), sprint_weight)
		var fold := Basis(Quaternion.IDENTITY.slerp(Quaternion(bore, fold_bore), tuck))
		var chest_target := skeleton.get_bone_global_pose(_chest).origin + CHEST_GRIP.lerp(carry_grip, sprint_weight)
		var grip := trigger.origin.lerp(chest_target, tuck)
		var grip_motion := Transform3D(fold, grip - fold * trigger.origin)
		_fold_arm(skeleton, _right_hand, grip_motion * trigger, -1.0)
		_fold_arm(skeleton, _left_hand, grip_motion * support, 1.0)


func _fit_animated_sidearm(skeleton: Skeleton3D) -> void:
	var right := skeleton.get_bone_global_pose(_right_hand)
	var firing := sidearm.grip_in_action(true).orthonormalized()
	sidearm.transform = firing.affine_inverse()
	var goal := _limit_direction(skeleton.global_basis.inverse() * aim_direction)
	var tuck := maxf(pullback, sprint_weight)
	var carry := CHEST_BORE.normalized().slerp(PISTOL_SPRINT_BORE.normalized(), sprint_weight)
	var bore := goal.lerp(carry, tuck).normalized()
	var weight := sidearm.reload_weight(reload_time, sidearm_empty_reload)
	var recoil := _shot_kick() * (1.0 - tuck)
	var tilted := Basis(Vector3.UP, -0.36 * weight) * Basis(Vector3.RIGHT, -0.12 * weight + 0.14 * recoil)
	var desired := Basis.looking_at(bore) * tilted
	var grip := right.origin
	var chest := skeleton.get_bone_global_pose(_chest).origin
	grip = grip.lerp(chest + CHEST_GRIP.lerp(PISTOL_SPRINT_GRIP, sprint_weight), tuck)
	var sight_height := skeleton.get_bone_global_pose(_head).origin.y - 0.20
	grip.y = lerpf(grip.y, sight_height, (ads_weight + _hip_fire_raise()) * (1.0 - tuck))
	grip -= bore * (0.035 * recoil)
	grip = grip.lerp(chest + Vector3(-0.02, 0.13, 0.20), weight)
	right = Transform3D(desired * firing.basis, grip)
	if weight <= 0.0:
		right.origin += _support_reach_correction(skeleton, (right * sidearm.transform * sidearm.grip_in_action(false)).origin)
	_fold_arm(skeleton, _right_hand, right, -1.0, 0.80)
	var gun := skeleton.get_bone_global_pose(_right_hand) * sidearm.transform
	var wrist := sidearm.fit_reload_wrist(reload_time, sidearm_empty_reload,
		skeleton.global_transform * gun, ReloadHandoff.pocket(skeleton))
	var support := sidearm.grip_in_action(false).orthonormalized().interpolate_with(wrist.orthonormalized(), weight)
	_fold_arm(skeleton, _left_hand, (gun * support).orthonormalized(), 1.0, 0.80)
	PistolHands.pose_sidearm_fingers(skeleton, weapon_kind, "Right", PistolHands.RIGHT_FINGERS, authored_avatar != null)
	PistolHands.pose_sidearm_fingers(skeleton, weapon_kind, "Left", PistolHands.LEFT_FINGERS, authored_avatar != null)


func _fit_shared_grip(skeleton: Skeleton3D, left: Transform3D, right: Transform3D, weapon: Transform3D, target: Vector3) -> void:
	var bore_goal := _limit_direction(target)
	var turn := Basis(Quaternion(-weapon.basis.z.normalized(), bore_goal))
	var level := Vector3.UP.slide(bore_goal).normalized()
	var actual_up := (turn * weapon.basis.y).slide(bore_goal).normalized()
	var roll := clampf(actual_up.signed_angle_to(level, bore_goal), -0.40, 0.40)
	turn = Basis(bore_goal, roll) * turn
	var reload_weight := _reload_weight()
	var kick := _shot_kick()
	# Turn the side of the gun into view and keep the magazine above the belt.
	turn = Basis(Vector3.UP, -0.54 * reload_weight) \
		* Basis(Vector3.RIGHT, -0.18 * reload_weight - kick * (0.075 if rifle else 0.10)) * turn
	var tuck := maxf(pullback, sprint_weight)
	turn = turn.slerp(Basis.IDENTITY, tuck)
	# A shared pivot preserves the relative transform of both hands and the pistol.
	var pivot := (left.origin + right.origin) * 0.5
	var shoulder_turn := Transform3D(turn, pivot - turn * pivot)
	skeleton.set_bone_global_pose(_left_shoulder, shoulder_turn * left)
	skeleton.set_bone_global_pose(_right_shoulder, shoulder_turn * right)
	var aim_raise := (ads_weight + _hip_fire_raise()) * (1.0 - tuck)
	if tuck > 0.0001 or reload_weight > 0.0 or aim_raise > 0.0001:
		var trigger := skeleton.get_bone_global_pose(_right_hand)
		var support := skeleton.get_bone_global_pose(_left_hand)
		var bore := -(trigger.basis * _shared_weapon_in_hand().basis).z.normalized()
		var carry_bore := RIFLE_SPRINT_BORE if rifle else PISTOL_SPRINT_BORE
		var carry_grip := RIFLE_SPRINT_GRIP if rifle else PISTOL_SPRINT_GRIP
		var fold_bore := CHEST_BORE.normalized().slerp(carry_bore.normalized(), sprint_weight)
		var fold := Basis(Quaternion.IDENTITY.slerp(Quaternion(bore, fold_bore), tuck))
		var chest_target := skeleton.get_bone_global_pose(_chest).origin + CHEST_GRIP.lerp(carry_grip, sprint_weight)
		var grip := trigger.origin.lerp(chest_target, tuck)
		var sight_height := skeleton.get_bone_global_pose(_head).origin.y - (0.16 if rifle else 0.20)
		grip.y = lerpf(grip.y, sight_height, aim_raise)
		grip -= bore_goal * (0.025 * kick * (1.0 - tuck))
		var reload_grip := Vector3(chest_target.x + 0.02, sight_height - 0.055, chest_target.z + 0.06)
		grip = grip.lerp(reload_grip, reload_weight)
		var grip_motion := Transform3D(fold, grip - fold * trigger.origin)
		_fold_arm(skeleton, _right_hand, grip_motion * trigger, -1.0, maxf(tuck, reload_weight))
		_fold_arm(skeleton, _left_hand, grip_motion * support, 1.0, maxf(tuck, reload_weight))
	if _revolver != null:
		_fit_revolver(skeleton, tuck)
	elif _support != null:
		_fit_support(skeleton, maxf(0.30, maxf(tuck, reload_weight)), reload_weight)


func _fit_world_grip(skeleton: Skeleton3D) -> void:
	# Fit the gun to this character's arm length and shoulder line. Their
	# ambient clips have no weapon pose and their proportions differ from the player.
	var lower := skeleton.get_bone_parent(_right_hand)
	var upper := skeleton.get_bone_parent(lower)
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var elbow := skeleton.get_bone_global_pose(lower).origin
	var hand := skeleton.get_bone_global_pose(_right_hand).origin
	var arm_length := shoulder.distance_to(elbow) + elbow.distance_to(hand)
	var reload_weight := _reload_weight()
	var kick := smoothstep(0.0, 0.045, shot_age) * (1.0 - smoothstep(0.045, 0.19, shot_age))
	var target := (skeleton.global_basis.inverse() * aim_direction).normalized()
	var bore := _limit_direction(target).lerp(Vector3(0.40, -0.27, 0.87), pullback).normalized()
	bore = Basis(Vector3.UP, -0.48 * reload_weight) * Basis(Vector3.RIGHT, -0.15 * reload_weight - 0.09 * kick) * bore
	var wrist_basis := Basis.looking_at(bore) * _weapon_in_hand.basis.inverse().orthonormalized()
	var forward := lerpf(0.63, 0.85, ads_weight) * (1.0 - 0.34 * reload_weight)
	var wrist_offset := Vector3(0.21, lerpf(-0.22, 0.05, ads_weight), forward)
	wrist_offset.y += bore.y * 0.34 + reload_weight * 0.06
	_fold_arm(skeleton, _right_hand, Transform3D(wrist_basis, shoulder + wrist_offset * arm_length), -1.0, 0.85)
	var gun := skeleton.get_bone_global_pose(_right_hand) * _weapon_in_hand
	var empty := _world_sidearm.anim.current_animation == &"ReloadEmpty"
	var loading := _world_sidearm.fit_reload_wrist(reload_time, empty, skeleton.global_transform * gun,
		ReloadHandoff.pocket(skeleton))
	var grip := _world_sidearm.grip_in_action(false).orthonormalized()
	grip = grip.interpolate_with(loading.orthonormalized(), _world_sidearm.reload_weight(reload_time, empty))
	_fold_arm(skeleton, _left_hand, (gun * grip).orthonormalized(), 1.0, 0.85)
	PistolHands.pose_sidearm_fingers(skeleton, PistolWeapon.Kind.PISTOL, "Left", PistolHands.LEFT_FINGERS)
	PistolHands.pose_sidearm_fingers(skeleton, PistolWeapon.Kind.PISTOL, "Right", PistolHands.RIGHT_FINGERS)


func _reload_weight() -> float:
	if _revolver != null:
		return _revolver.reload_hand_weight()
	if rifle:
		return AR15Weapon.rifle_magazine_hand_weight(reload_time)
	var time := _pistol.anim.current_animation_position if _pistol != null and _pistol.is_reloading() else reload_time
	return smoothstep(0.0, 0.10, time) * (1.0 - smoothstep(0.80, 1.15, time))


func _hip_fire_raise() -> float:
	# Keep the arms up between consecutive shots, then return to the carry pose.
	return (1.0 - ads_weight) * 0.70 * _fire_brace


func _shot_kick() -> float:
	return smoothstep(0.0, 0.04, shot_age) * (1.0 - smoothstep(0.04, 0.18, shot_age))


func _fit_support(skeleton: Skeleton3D, tuck: float, reload_weight: float) -> void:
	var right := skeleton.get_bone_global_pose(_right_hand)
	var support_in_model := _support.transform
	var magazine := Transform3D.IDENTITY
	if reload_weight > 0.0:
		magazine = _magazine_wrist()
		support_in_model = support_in_model.interpolate_with(magazine, reload_weight)
		support_in_model.origin.x -= 0.16 * reload_weight * (1.0 - reload_weight)
	var support := _shared_weapon_in_hand() * support_in_model
	var correction := _support_reach_correction(skeleton, (right * support).origin)
	if not correction.is_zero_approx():
		right.origin += correction
		_fold_arm(skeleton, _right_hand, right, -1.0, tuck)
		right = skeleton.get_bone_global_pose(_right_hand)
	var stages := ReloadHandoff.RIFLE if rifle else ReloadHandoff.PISTOL
	var reach := ReloadHandoff.reach(reload_time, stages)
	var shift := Vector3.ZERO
	if reach > 0.0:
		var weapon_pose := skeleton.global_transform * right * _shared_weapon_in_hand()
		shift = (weapon_pose.affine_inverse() * ReloadHandoff.pocket(skeleton) - magazine.origin) * reach
	var wrist := (right * support).orthonormalized()
	wrist.origin += (right * _shared_weapon_in_hand()).basis * shift * reload_weight
	_fold_arm(skeleton, _left_hand, wrist, 1.0, tuck)
	if rifle:
		_magazine_handoff.present(_rifle_magazine, _support.get_parent_node_3d(), _rifle_magazine.transform,
			shift, reload_time, stages)
	elif _pistol_magazine != null:
		var attachment := _pistol_magazine.get_parent() as BoneAttachment3D
		if attachment != null and reload_time >= 0.0:
			attachment.on_skeleton_update()
		_magazine_handoff.present(_pistol_magazine, _pistol, _pistol_magazine_rest, shift, reload_time, stages)
	if rifle:
		PistolHands.apply_rifle_fingers(skeleton, PistolWeapon.Kind.AR15, authored_avatar != null)
	else:
		_pose_fingers(skeleton, "Right", PistolHands.RIGHT_FINGERS)
		_pose_fingers(skeleton, "Left", PistolHands.LEFT_FINGERS)
	if reload_weight > 0.0:
		for index: int in 2:
			var thumb := skeleton.find_bone("Left" + PistolHands.FINGER_JOINTS[index])
			if thumb < 0:
				continue
			var curl := Quaternion(Vector3.BACK, deg_to_rad(20.0)) if index == 0 else Quaternion(Vector3.RIGHT, deg_to_rad(8.0))
			var rest := skeleton.get_bone_pose_rotation(thumb)
			skeleton.set_bone_pose_rotation(thumb, rest.slerp(rest * curl, reload_weight))


func _magazine_wrist() -> Transform3D:
	if rifle:
		var model := _support.get_parent_node_3d()
		var anchor := _rifle_magazine_rest + Vector3.DOWN * AR15Weapon.magazine_drop(reload_time)
		var magazine_grip := model.to_local(_rifle_magazine.get_parent_node_3d().to_global(anchor
			+ _rifle_magazine.basis * Vector3(-0.049, -0.070, 0.025)))
		var grip_basis := Basis(Vector3.RIGHT, PistolWeapon.MAGAZINE_GRIP_PITCH) * AR15Weapon.RELOAD_GRIP_BASIS
		return Transform3D(grip_basis, magazine_grip)
	var magazine := _pistol_rig.get_bone_global_pose(_magazine_bone)
	var local := _pistol.global_transform.affine_inverse() * _pistol_rig.global_transform * magazine
	var wrist_basis := Basis(Vector3.RIGHT, PistolWeapon.MAGAZINE_GRIP_PITCH) * _support.basis
	return Transform3D(wrist_basis, local.origin + Vector3(-0.036, -0.037, 0.015))


func _pose_fingers(skeleton: Skeleton3D, side: String, offsets: Array[Quaternion]) -> void:
	for index: int in PistolHands.FINGER_JOINTS.size():
		var bone := skeleton.find_bone(side + PistolHands.FINGER_JOINTS[index])
		if bone >= 0:
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * offsets[index])


func _fit_revolver(skeleton: Skeleton3D, tuck: float) -> void:
	var right := skeleton.get_bone_global_pose(_right_hand)
	var right_grip := _revolver.wrist_in_model(false)
	var weapon := right * _weapon_in_hand
	var target := (weapon * right_grip).orthonormalized()
	_revolver.fit_loader(Vector3.INF, Transform3D.IDENTITY)
	var support := _revolver.support_wrist_in_model()
	# Bring the gun toward the body when the reload takes the support wrist past its reach.
	target.origin += _support_reach_correction(skeleton, (weapon * support).origin)
	if not right.is_equal_approx(target):
		_fold_arm(skeleton, _right_hand, target, -1.0, tuck)
	# Mount to the solved wrist so recoil and reload keep contact with the palm.
	_revolver_mount.transform = _revolver.held_transform(right_grip)
	weapon = skeleton.get_bone_global_pose(_right_hand) * _revolver_mount.transform
	_revolver.fit_loader(ReloadHandoff.pocket(skeleton), skeleton.global_transform * weapon)
	support = _revolver.support_wrist_in_model()
	var free_wrist := 0.0
	if authored_avatar != null and _revolver.is_reloading():
		free_wrist = ReloadHandoff.free_hand_weight(_revolver.elapsed, ReloadHandoff.REVOLVER)
	_fold_arm(skeleton, _left_hand, (weapon * support).orthonormalized(), 1.0, tuck, free_wrist)
	RevolverGrip.apply(skeleton, _revolver.elapsed, _revolver.reload_hand_weight())


func _support_reach_correction(skeleton: Skeleton3D, grip: Vector3) -> Vector3:
	var forearm := skeleton.get_bone_parent(_left_hand)
	var shoulder := skeleton.get_bone_global_pose(skeleton.get_bone_parent(forearm)).origin
	var reach := skeleton.get_bone_pose_position(forearm).length() + skeleton.get_bone_pose_position(_left_hand).length() - 0.01
	var span := grip - shoulder
	return span.limit_length(reach) - span


func _fold_arm(skeleton: Skeleton3D, hand_idx: int, goal: Transform3D, side: float,
		tuck: float = 0.0, free_wrist: float = 0.0) -> void:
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
	if reach.length_squared() < 0.000001 or minf(a, b) < 0.001:
		return
	var axis := reach.normalized()
	var distance := clampf(reach.length(), absf(a - b) + 0.001, a + b - 0.001)
	var along := (a * a - b * b + distance * distance) / (2.0 * distance)
	var straight := Vector3.ZERO
	if authored_avatar != null:
		var rest := skeleton.get_bone_rest(hand_idx)
		straight = (goal.basis * rest.basis.inverse() * rest.origin).normalized()
		var forearm_cone := acos(clampf((distance - along) / b, -1.0, 1.0))
		var best_bend := absf(straight.angle_to(axis) - forearm_cone)
		if best_bend > deg_to_rad(72.0):
			# Let the shoulder follow a tight reach a little before folding the elbow.
			var elbow_goal := goal.origin - straight * b
			var anchor := elbow_goal + elbow_goal.direction_to(upper.origin) * a
			upper.origin += (anchor - upper.origin).limit_length(0.070) \
				* smoothstep(deg_to_rad(72.0), deg_to_rad(100.0), best_bend)
			reach = goal.origin - upper.origin
			axis = reach.normalized()
			distance = clampf(reach.length(), absf(a - b) + 0.001, a + b - 0.001)
			along = (a * a - b * b + distance * distance) / (2.0 * distance)
	# Keep the elbow on the authored side while folding it down beside the ribs.
	var ribs := Vector3(side * 0.18, -1.0, -0.12).slide(axis).normalized()
	var bend := upper_link.slide(axis).normalized().lerp(ribs, tuck).normalized()
	if bend.is_zero_approx():
		bend = ribs
	var center := upper.origin + along * axis
	var radius := sqrt(maxf(0.0, a * a - along * along))
	var wrist := upper.origin + axis * distance
	if authored_avatar != null:
		var toward_grip := -straight.slide(axis).normalized()
		if not toward_grip.is_zero_approx():
			var wrist_bend := straight.angle_to(wrist - (center + bend * radius))
			bend = bend.slerp(toward_grip, smoothstep(deg_to_rad(58.0), deg_to_rad(95.0), wrist_bend)).normalized()
	var elbow := center + radius * bend
	upper.basis = Basis(Quaternion(upper_link.normalized(), (elbow - upper.origin).normalized())) * upper.basis
	skeleton.set_bone_global_pose(upper_idx, upper)
	lower = skeleton.get_bone_global_pose(lower_idx)
	hand = skeleton.get_bone_global_pose(hand_idx)
	lower.basis = Basis(Quaternion((hand.origin - lower.origin).normalized(), (wrist - lower.origin).normalized())) * lower.basis
	skeleton.set_bone_global_pose(lower_idx, lower)
	hand = skeleton.get_bone_global_pose(hand_idx)
	hand.basis = goal.basis
	if free_wrist > 0.0:
		hand.basis = ReloadHandoff.relax_wrist(goal.basis, straight, lower.origin.direction_to(wrist), deg_to_rad(58.0), free_wrist)
	skeleton.set_bone_global_pose(hand_idx, hand)


func _limit_direction(target: Vector3) -> Vector3:
	# CoolGuy faces local +Z. Limit the arms before they reach the head or torso.
	var pitch := clampf(asin(clampf(target.y, -1.0, 1.0)), MIN_PITCH, MAX_PITCH)
	var horizontal := cos(pitch)
	var yaw := clampf(asin(clampf(target.x / horizontal, -1.0, 1.0)), -MAX_YAW, MAX_YAW)
	return Vector3(sin(yaw) * horizontal, sin(pitch), cos(yaw) * horizontal)
