class_name PistolHands
extends Node3D
## Camera-relative arms built from the player's existing skin and meshes.

const ArmMesh := preload("res://scripts/presentation/pistol_arm_mesh.gd")
const BERETTA_GRIP := preload("res://assets/weapons/beretta_92fs/grip.gd")
const DESERT_EAGLE_GRIP := preload("res://assets/weapons/desert_eagle/grip.gd")
const PISTOL_LOCOMOTION := preload("res://assets/characters/cool_guy/pistol_locomotion.tres")
const RIFLE_LOCOMOTION := preload("res://assets/characters/cool_guy/ar15_locomotion.tres")
const VECTOR_LOCOMOTION := preload("res://assets/weapons/kriss_vector/locomotion.tres")
const MP5_LOCOMOTION := preload("res://assets/weapons/mp5/locomotion.tres")
const REMINGTON_870_LOCOMOTION := preload("res://assets/weapons/remington_870/locomotion.tres")
const HK416_POSE := preload("res://assets/weapons/hk416/grip_pose.gd")
const AK103_POSE := preload("res://assets/weapons/ak103/body_grip.gd")
const PISTOL_RIGHT_ELBOW := Vector3(-0.37, 0.74, 0.15)
const PISTOL_LEFT_ELBOW := Vector3(0.37, 0.74, 0.15)
const UNARMED_SPRINT := -2
# The Vector's right elbow is authored in the right wrist marker's space.
const VECTOR_RIGHT_ELBOW := Vector3(0.060164, -0.195254, -0.067157)
# Down and outward from the MP5's camera-relative shoulder.
const MP5_RIGHT_ELBOW_DIRECTION := Vector3(-0.2, -1.0, -0.15)
# The view rig uses its own support elbow pole to match the camera-relative shoulder.
const RIFLE_LEFT_ELBOW := Vector3(0.40, 0.82, 0.22)
const SHOTGUN_LEFT_ELBOW := Vector3(0.45, 0.71, 0.20)
const RevolverGrip := preload("res://scripts/presentation/revolver_grip.gd")
const SmokingGrip := preload("res://scripts/presentation/smoking_grip.gd")
const ReloadHandoff := preload("res://scripts/presentation/reload_handoff.gd")
const RIFLE_GRIP_SOURCE := preload("res://assets/characters/cool_guy/character.glb")
const REVOLVER_LEFT_ELBOW := Vector3(0.11, 0.82, -0.22)
const REVOLVER_FIRING_ARM_BEND := Vector3(-0.74, -1.0, -0.10)
const RIFLE_RIGHT_ELBOW := Vector3(-0.43, 0.72, -0.02)
const GRENADE_RIGHT_ELBOW := Vector3(-0.41, 1.07, -0.08)
const GRENADE_LEFT_ELBOW := Vector3(0.44, 1.01, -0.03)
const PISTOL_SHOULDER_SHIFT := 0.07
const SWEATER_WALL_CLEARANCE := 0.16
const RIFLE_INSPECTION_SHOULDER_SHIFT := Vector3(0.04, -0.24, 0.10)
const SIDEARM_INSPECTION_SHOULDER_SHIFT := Vector3(0.04, 0.095, -0.11)
const INSPECTION_SUPPORT_DROP := Vector3(-0.08, -0.73, 0.10)
const FINGER_JOINTS: Array[String] = [
	"ThumbMetacarpal", "ThumbProximal", "ThumbDistal",
	"IndexProximal", "IndexIntermediate", "IndexDistal",
	"MiddleProximal", "MiddleIntermediate", "MiddleDistal",
	"RingProximal", "RingIntermediate", "RingDistal",
	"LittleProximal", "LittleIntermediate", "LittleDistal",
]
# Frame 8 of the Blender grip, relative to the imported rig's rest pose.
const RIGHT_FINGERS: Array[Quaternion] = [
	Quaternion(-0.5729208, 0.0270509, -0.0007772, 0.8191638),
	Quaternion(0.1621155, -0.1135899, -0.1125376, 0.9737306),
	Quaternion(0.1450488, -0.0461837, -0.0974503, 0.98353),
	Quaternion(0.2395079, -0.0759656, 0.0011562, 0.9679173),
	Quaternion(-0.4041808, -0.0184309, -0.0630613, 0.9123165),
	Quaternion(-0.1712895, -0.0082572, 0.032092, 0.9846633),
	Quaternion(-0.4755522, -0.0332976, -0.3148195, 0.8207497),
	Quaternion(-0.4547054, -0.1429174, -0.0094031, 0.8790502),
	Quaternion.IDENTITY,
	Quaternion(-0.5430005, -0.0557619, -0.2143565, 0.8099952),
	Quaternion(-0.3206975, -0.0877047, -0.0511383, 0.9417249),
	Quaternion.IDENTITY,
	Quaternion(-0.4527437, -0.0137762, -0.1307239, 0.8818983),
	Quaternion(-0.002265, -0.0763998, -0.0858575, 0.9933713),
	Quaternion.IDENTITY,
]
const LEFT_FINGERS: Array[Quaternion] = [
	Quaternion.IDENTITY,
	Quaternion(0.1279686, -0.0231867, 0.1109998, 0.9852743),
	Quaternion(0.0423535, -0.0232531, 0.0312728, 0.9983424),
	Quaternion(-0.2841711, 0.0009257, 0.0709451, 0.9561447),
	Quaternion(-0.2427191, -0.0289503, 0.1207918, 0.9621116),
	Quaternion.IDENTITY,
	Quaternion(-0.3015095, 0.0099938, 0.0028839, 0.9534064),
	Quaternion(-0.2247056, 0.0475062, 0.0430282, 0.9723164),
	Quaternion.IDENTITY,
	Quaternion(-0.368999, 0.034755, -0.0214373, 0.9285323),
	Quaternion(-0.1994801, -0.0004991, 0.045013, 0.9788673),
	Quaternion.IDENTITY,
	Quaternion(-0.5578259, -0.0061236, 0.0332943, 0.8292673),
	Quaternion.IDENTITY,
	Quaternion.IDENTITY,
]
const FINGER_POSITION_OFFSETS := {
	"RightRingProximal": Vector3(0.0002725, -0.0000751, 0.0000076),
	"RightLittleProximal": Vector3(-0.0018856, -0.0124492, 0.0024419),
}

var _skeleton: Skeleton3D
var _body_skeleton: Skeleton3D
var _body_hands: MeshInstance3D
var _body_sweater: MeshInstance3D
var _body_wrist_accessory: MeshInstance3D
var _sleeves: MeshInstance3D
var _right_ik: SkeletonIK3D
var _left_ik: SkeletonIK3D
var _right_shoulder := Vector3.ZERO
var _right_arm_length := 0.0
var _right_forearm_length := 0.0
var _hk_arm_pose := preload("res://scripts/presentation/hk416_arm_pose.gd").new()
var _sleeve_bend: ArmMesh
var _weapon_kind: int = PistolWeapon.Kind.PISTOL
var _grenade: GrenadeModel
var _view_materials := WeaponViewMaterials.new()
var _rifle_left_fingers: Array[Transform3D] = []
var _foregrip_fingers: Array[Transform3D] = []
var _angled_grip_fingers: Array[Transform3D] = []
var _tracksuit := false
var _retarget_grip := false
var _shoulder_height_offset := 0.0
static var _grip_source_rest: Dictionary[StringName, Transform3D] = {}
static var _reference_shoulder_height := 0.0


func setup(source: Skeleton3D, body_hands: MeshInstance3D, body_sweater: MeshInstance3D,
		tracksuit: bool = false, retarget_grip: bool = false, wrist_accessory: MeshInstance3D = null) -> void:
	_body_skeleton = source
	_body_hands = body_hands
	_body_sweater = body_sweater
	_body_wrist_accessory = wrist_accessory
	_tracksuit = tracksuit
	_retarget_grip = retarget_grip
	rotation.y = PI
	_skeleton = Skeleton3D.new()
	_skeleton.name = "Skeleton3D"
	for bone in source.get_bone_count():
		_skeleton.add_bone(source.get_bone_name(bone))
		_skeleton.set_bone_parent(bone, source.get_bone_parent(bone))
		_skeleton.set_bone_rest(bone, source.get_bone_rest(bone))
	_skeleton.reset_bone_poses()
	add_child(_skeleton)
	_add_mesh(body_hands, body_hands.mesh, body_hands.skin, source)
	if _body_wrist_accessory != null:
		_add_mesh(_body_wrist_accessory, _body_wrist_accessory.mesh, _body_wrist_accessory.skin, source)
	_sleeve_bend = ArmMesh.new()
	_sleeve_bend.tracksuit = _tracksuit
	_sleeve_bend.fit_grip_bend = _retarget_grip
	var sleeve_skin := body_sweater.skin.duplicate() as Skin if body_sweater.skin != null else null
	_sleeve_bend.build_sleeves(body_sweater, _skeleton, sleeve_skin, body_hands)
	_sleeves = _add_mesh(body_sweater, _sleeve_bend.pistol_sleeves, sleeve_skin, source)
	_pose_fingers("Right", RIGHT_FINGERS)
	_pose_fingers("Left", LEFT_FINGERS)
	_right_ik = _add_ik("Right", PISTOL_RIGHT_ELBOW)
	_left_ik = _add_ik("Left", PISTOL_LEFT_ELBOW)
	_sleeve_bend.right_ik = _right_ik
	_sleeve_bend.left_ik = _left_ik
	_right_shoulder = _skeleton.get_bone_global_rest(_skeleton.find_bone(&"RightUpperArm")).origin
	if _retarget_grip:
		_cache_grip_reference()
		_shoulder_height_offset = _right_shoulder.y - _reference_shoulder_height
	_right_arm_length = _skeleton.get_bone_rest(_skeleton.find_bone(&"RightLowerArm")).origin.length()
	_right_forearm_length = _skeleton.get_bone_rest(_skeleton.find_bone(&"RightHand")).origin.length()
	_hk_arm_pose.active = false
	_hk_arm_pose.fit_arm_lengths = _retarget_grip
	_skeleton.add_child(_hk_arm_pose)
	# Skeleton modifiers run in child order, so the sleeves use the solved pose.
	_skeleton.add_child(_sleeve_bend)


func set_drawn(drawn: bool) -> void:
	visible = drawn
	var body_layer := PlayerViewLayers.EXTERNAL_BODY
	if not drawn:
		body_layer |= PlayerViewLayers.UPPER_BODY
	_body_hands.layers = body_layer
	_body_sweater.layers = body_layer
	if _body_wrist_accessory != null:
		_body_wrist_accessory.layers = body_layer
	_right_ik.active = drawn
	_left_ik.active = drawn
	if not drawn:
		_hk_arm_pose.active = false
	_sleeve_bend.active = drawn
	if not drawn and is_instance_valid(_grenade):
		_grenade.hide()


func follow(weapon: PistolWeapon, pullback: float = 0.0, inspection_weight: float = 0.0, sprint_weight: float = 0.0) -> void:
	if is_instance_valid(_grenade):
		_grenade.hide()
	_view_materials.set_pullback(pullback)
	if weapon.kind != _weapon_kind:
		_set_grip(weapon.kind)
	if _retarget_grip:
		_sleeve_bend.reset_shoulder_positions()
		_sleeve_bend.free_support_hand = 0.0
		if weapon.kind in [PistolWeapon.Kind.HK416, PistolWeapon.Kind.VECTOR, PistolWeapon.Kind.MP5]:
			_sleeve_bend.free_support_hand = ReloadHandoff.free_hand_weight(
				weapon.get_magazine_reload_time(), AnimatedWeaponModel.BOX_STAGES)
	var rifle := PistolWeapon.uses_long_gun_pose(_weapon_kind)
	var camera := get_parent() as Camera3D
	var center := camera.to_local(weapon.motion.global_position)
	weapon.sync_hand_grips(ReloadHandoff.pocket(_body_skeleton) if weapon.get_reload_hand_weight() > 0.0 else Vector3.INF)
	var right_target := weapon.get_right_hand_target()
	var reload_weight := weapon.get_reload_hand_weight()
	var left_target := weapon.get_left_hand_target()
	var revolver_aim := 0.0
	var mount := weapon.get_parent() as PistolAim
	var ads := mount.get_visible_ads_weight() if mount != null else 0.0
	if weapon is RevolverWeapon and mount != null:
		revolver_aim = ads * (1.0 - reload_weight)
	_hk_arm_pose.active = weapon.kind == PistolWeapon.Kind.HK416
	_hk_arm_pose.support_override = 0.0
	if _hk_arm_pose.active:
		_hk_arm_pose.model = (weapon as HK416Weapon).model
		_hk_arm_pose.grip_weight = (1.0 - reload_weight) * (1.0 - pullback)
	# Keep the sleeves below the view and the two wrists within arm's reach.
	if rifle:
		position = Vector3(center.x * 0.76, center.y - 1.12 - _shoulder_height_offset, center.z + 0.10)
		if _weapon_kind in [PistolWeapon.Kind.HK416, PistolWeapon.Kind.SCAR_L, PistolWeapon.Kind.AK103]:
			# Let the hands lift the long magazine while the elbows stay below the camera.
			position.y -= 0.085 * reload_weight
		elif PistolWeapon.is_shotgun(_weapon_kind):
			# Longer arms let the shoulder stay behind the trigger hand
			# while the support arm reaches around the stock and drum.
			position.z += 0.07 if _retarget_grip else -0.10 - 0.085 * weapon.motion.ads_weight
			position.y -= 0.23 * weapon.motion.ads_weight
		if _tracksuit:
			position.z += _sleeve_bend.limit_shoulder_shift(0.045, camera.global_basis.z,
				left_target.origin, right_target.origin)
	else:
		position = Vector3(center.x * 0.68, center.y - 1.18 - _shoulder_height_offset, center.z + 0.30)
		if weapon is RevolverWeapon:
			# Keep the rear ends of the sleeves below the camera as the gun opens.
			position = Vector3(center.x * 0.53, center.y - lerpf(1.065, 1.185, reload_weight) - 0.10 * revolver_aim - _shoulder_height_offset,
				center.z + 0.285 + 0.030 * revolver_aim + 0.025 * reload_weight)
		position.z += _sleeve_bend.limit_shoulder_shift(PISTOL_SHOULDER_SHIFT,
			camera.global_basis.z, left_target.origin, right_target.origin)
	# Let the wrists come back toward the shoulders instead of carrying the
	# whole arm rig backward with them. The existing elbow poles guide the bend.
	position.z -= 0.065 * pullback
	var inspection_shift := RIFLE_INSPECTION_SHOULDER_SHIFT if rifle else SIDEARM_INSPECTION_SHOULDER_SHIFT
	position += inspection_shift * inspection_weight
	_right_ik.target = right_target
	var support_target := left_target
	if not weapon is RevolverWeapon:
		support_target = support_target.interpolate_with(weapon.get_reload_hand_target(), reload_weight)
	# Wall pullback lifts the weapon. Keep the sweater's shoulder ends below the view
	# as far as both wrist targets allow.
	var clearance := SWEATER_WALL_CLEARANCE * pullback if not _tracksuit else 0.0
	if _tracksuit or sprint_weight > 0.0 or weapon is RevolverWeapon:
		clearance += 0.025 + 0.045 * sprint_weight + (0.095 if _tracksuit else 0.045) * ads * (1.0 - reload_weight)
	if clearance > 0.0:
		position.y -= _sleeve_bend.limit_shoulder_shift(clearance, -camera.global_basis.y, support_target.origin, right_target.origin)
	if not _retarget_grip and (clearance > 0.0 or (_weapon_kind != PistolWeapon.Kind.AR15 and not weapon is RevolverWeapon)):
		global_position += _sleeve_bend.grip_reach_correction(support_target.origin, right_target.origin)
	# Release the support hand and lower it below the camera during inspection.
	support_target.origin += camera.global_basis * (INSPECTION_SUPPORT_DROP * inspection_weight)
	_left_ik.target = support_target
	_hk_arm_pose.support_target = support_target
	if _weapon_kind in [PistolWeapon.Kind.MP5, PistolWeapon.Kind.SCAR_L, PistolWeapon.Kind.AK103] or PistolWeapon.is_shotgun(_weapon_kind):
		_right_ik.magnet = _lower_right_elbow(_skeleton.to_local(right_target.origin))
	elif _weapon_kind == PistolWeapon.Kind.VECTOR:
		_right_ik.magnet = _skeleton.to_local(right_target * VECTOR_RIGHT_ELBOW)
	if rifle and (_weapon_kind == PistolWeapon.Kind.AR15 or _tracksuit or reload_weight > 0.0):
		var shoulder_weight := 1.0 - reload_weight
		if PistolWeapon.is_smg(_weapon_kind) or _weapon_kind == PistolWeapon.Kind.AA12:
			shoulder_weight = 1.0
		_left_ik.magnet = _grip_elbow(camera, support_target, _left_ik, RIFLE_LEFT_ELBOW, -1.0, shoulder_weight)
		if _weapon_kind in [PistolWeapon.Kind.AR15, PistolWeapon.Kind.HK416]:
			_right_ik.magnet = _grip_elbow(camera, right_target, _right_ik, RIFLE_RIGHT_ELBOW, 1.0, 1.0 - reload_weight)
	if weapon is RevolverWeapon:
		RevolverGrip.apply(_skeleton, weapon.revolver.elapsed, reload_weight)
		_right_ik.magnet = _grip_elbow(camera, right_target, _right_ik, _right_shoulder + REVOLVER_FIRING_ARM_BEND, 1.0, 1.0 - reload_weight)
		_left_ik.magnet = _grip_elbow(camera, left_target, _left_ik, REVOLVER_LEFT_ELBOW, -1.0, 1.0 - reload_weight)
	elif not rifle:
		_right_ik.magnet = _grip_elbow(camera, right_target, _right_ik, PISTOL_RIGHT_ELBOW, 1.0, 1.0)
		_left_ik.magnet = _grip_elbow(camera, support_target, _left_ik, PISTOL_LEFT_ELBOW, -1.0, 1.0 - reload_weight)
		# Start from the authored finger pose every frame so repeated reloads
		# cannot accumulate curl, and cancellation restores the support grip.
		_pose_fingers("Left", LEFT_FINGERS)
		for finger: String in ["Index", "Middle", "Ring", "Little"]:
			for joint: String in ["Proximal", "Intermediate"]:
				var bone := _skeleton.find_bone("Left" + finger + joint)
				var pose := _skeleton.get_bone_pose_rotation(bone)
				_skeleton.set_bone_pose_rotation(bone, pose * Quaternion(Vector3.RIGHT, -0.18 * reload_weight))
	else:
		var grip := weapon.get_module_mask() & HK416Model.GRIPS
		for joint: int in FINGER_JOINTS.size():
			var bone_name := "Left" + FINGER_JOINTS[joint]
			var bone := _skeleton.find_bone(bone_name)
			var curl := -0.25 if joint >= 3 else 0.08
			if _weapon_kind == PistolWeapon.Kind.REMINGTON_870:
				# The supported fingers close around one shell while the rest
				# stay curled out of the loading gate.
				curl = -0.52 if joint >= 6 else (-0.25 if joint >= 3 else 0.22)
			var pose := _rifle_left_fingers[joint]
			var grip_pose := pose
			match grip:
				HK416Model.Module.FOREGRIP: grip_pose = _foregrip_fingers[joint]
				HK416Model.Module.ANGLED_GRIP: grip_pose = _angled_grip_fingers[joint]
				HK416Model.Module.HAND_STOP:
					grip_pose = HK416_POSE.HAND_STOP_FINGERS[bone_name]
					if _retarget_grip:
						grip_pose = retarget_grip_pose(_skeleton, bone, grip_pose)
			if grip != 0:
				pose = grip_pose.interpolate_with(pose, reload_weight)
			pose.basis *= Basis(Vector3.RIGHT, curl * reload_weight)
			_skeleton.set_bone_pose(bone, pose)
	if _retarget_grip:
		_sleeve_bend.fit_reaching_shoulders(camera, support_target.origin, right_target.origin)


func follow_smoking(prop_pose: Transform3D, stem_length: float, weight: float, elbow: Vector3) -> void:
	SmokingGrip.apply_pinch(_skeleton, "Left", weight, true)
	var wrist := SmokingGrip.wrist_pose(prop_pose, true, stem_length)
	# Use this avatar's posed fingers. The view skeleton has different finger
	# offsets from the animated body, even when both use the same prop pose.
	var hand := _skeleton.get_bone_global_pose(_skeleton.find_bone(&"LeftHand"))
	var index := _skeleton.get_bone_global_pose(_skeleton.find_bone(&"LeftIndexIntermediate")).origin
	var middle := _skeleton.get_bone_global_pose(_skeleton.find_bone(&"LeftMiddleIntermediate")).origin
	var pinch := hand.affine_inverse() * index.lerp(middle, 0.5)
	var contact := prop_pose * (Vector3.UP * minf(0.026, stem_length * 0.48))
	wrist.origin = contact - wrist.basis * pinch
	_left_ik.target = _left_ik.target.interpolate_with(wrist, weight)
	var camera := get_parent() as Camera3D
	_left_ik.magnet = _grip_elbow(camera, _left_ik.target, _left_ik, PISTOL_LEFT_ELBOW, -1.0, weight)
	_left_ik.magnet = _left_ik.magnet.lerp(_skeleton.to_local(elbow), weight)


func follow_support_hand(wrist: Transform3D, weight: float) -> void:
	_left_ik.target = _left_ik.target.interpolate_with(wrist, weight)
	_hk_arm_pose.support_target = _left_ik.target
	_hk_arm_pose.support_override = weight
	var camera := get_parent() as Camera3D
	var previous_pole := _left_ik.magnet
	var elbow := _grip_elbow(camera, _left_ik.target, _left_ik, PISTOL_LEFT_ELBOW, -1.0, weight)
	_left_ik.magnet = previous_pole.lerp(elbow, weight)
	SmokingGrip.apply_pinch(_skeleton, "Left", weight, true)


func follow_unarmed_sprint(weight: float) -> void:
	var camera := get_parent() as Camera3D
	if _weapon_kind != UNARMED_SPRINT:
		_weapon_kind = UNARMED_SPRINT
		_hk_arm_pose.active = false
		_view_materials.set_pullback(0.0)
		_sleeve_bend.free_support_hand = 0.0
		_sleeve_bend.use_pistol_sleeves = true
		_sleeves.mesh = _sleeve_bend.pistol_sleeves
	_sleeve_bend.reset_shoulder_positions()
	position = Vector3(0, -1.60 - _shoulder_height_offset, 0.08)
	var left_bone := _body_skeleton.find_bone(&"LeftHand")
	var right_bone := _body_skeleton.find_bone(&"RightHand")
	var left_hand_z := _body_skeleton.get_bone_global_pose(left_bone).origin.z
	var right_hand_z := _body_skeleton.get_bone_global_pose(right_bone).origin.z
	var use_cadence := absf(left_hand_z - right_hand_z) < 0.14
	var cadence_t := float(Time.get_ticks_msec()) * 0.001 * 10.5
	for ik: SkeletonIK3D in [_left_ik, _right_ik]:
		var left := ik == _left_ik
		var side := -1.0 if left else 1.0
		var hand := _body_skeleton.get_bone_global_pose(left_bone if left else right_bone)
		var swing := smoothstep(-0.15, 0.33, hand.origin.z)
		if use_cadence:
			var synth := 0.5 + 0.5 * sin(cadence_t + (0.0 if left else PI))
			swing = maxf(swing, synth * 0.92)
		var wrist := (_body_skeleton.global_transform * hand).orthonormalized()
		if use_cadence:
			# Align flat-handed rigs into natural inward-facing runner fists.
			var inward := camera.global_basis * Vector3(-side * 0.85, 0.32, -0.42).normalized()
			var up_arm := camera.global_basis * Vector3(side * 0.12, 0.85, -0.52).normalized()
			var palm := inward.cross(up_arm).normalized()
			wrist.basis = Basis(palm if left else -palm, up_arm, inward).orthonormalized()
		var forward := camera.to_global(Vector3(side * 0.22, lerpf(-0.46, -0.25, swing), lerpf(-0.27, -0.46, swing)))
		wrist.origin = wrist.origin.lerp(forward, weight)
		ik.target = wrist
		var pole := PISTOL_LEFT_ELBOW if left else PISTOL_RIGHT_ELBOW
		ik.magnet = _grip_elbow(camera, wrist, ik, pole, side, 1.0)
		var prefix := "Left" if left else "Right"
		var body_curl := _body_finger_curl(prefix)
		if body_curl > 0.22:
			for joint: String in FINGER_JOINTS:
				var bone := _body_skeleton.find_bone(prefix + joint)
				_skeleton.set_bone_pose(bone, _body_skeleton.get_bone_pose(bone))
		else:
			_apply_runner_fist(prefix, weight)
	_sleeve_bend.fit_reaching_shoulders(camera, _left_ik.target.origin, _right_ik.target.origin)


func _body_finger_curl(prefix: String) -> float:
	var idx := _body_skeleton.find_bone(prefix + "IndexProximal")
	if idx < 0:
		return 0.0
	var rest_q := _body_skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()
	return rest_q.angle_to(_body_skeleton.get_bone_pose_rotation(idx))


func _apply_runner_fist(prefix: String, weight: float) -> void:
	for joint: String in FINGER_JOINTS:
		var bone := _skeleton.find_bone(prefix + joint)
		if bone < 0:
			continue
		var rest := _skeleton.get_bone_rest(bone)
		var curl := 0.0
		if joint.begins_with("Thumb"):
			curl = 0.45 if joint.ends_with("Metacarpal") else 0.55
			var axis := Vector3.UP * (-1.0 if prefix == "Left" else 1.0) + Vector3.RIGHT * 0.6
			_skeleton.set_bone_pose_rotation(bone, rest.basis.get_rotation_quaternion() * Quaternion(axis.normalized(), curl * weight))
		else:
			curl = -1.15 if joint.ends_with("Proximal") else (-1.25 if joint.ends_with("Intermediate") else -0.75)
			_skeleton.set_bone_pose_rotation(bone, rest.basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, curl * weight))
		_skeleton.set_bone_pose_position(bone, rest.origin)


func _grip_elbow(camera: Camera3D, wrist: Transform3D, ik: SkeletonIK3D, reload_pole: Vector3,
		side: float, weight: float) -> Vector3:
	var hand := _skeleton.find_bone(ik.tip_bone)
	var lower := _skeleton.get_bone_parent(hand)
	var upper := _skeleton.get_bone_parent(lower)
	var forearm := _skeleton.get_bone_rest(hand)
	# Start at the actual glove. Each forearm trails its own grip down and back,
	# with a little of the authored wrist roll. The rifle grips are at different depths.
	var back := camera.global_basis * Vector3(side * 0.62, -0.92, 0.80).normalized()
	var wrist_axis := wrist.basis * forearm.basis.inverse() * forearm.origin.normalized()
	var elbow := wrist.origin + (back - wrist_axis * 0.28).normalized() * forearm.origin.length()
	var shoulder_anchor := camera.to_global(Vector3(side * 0.19, -0.32, 0.025))
	var upper_length := _skeleton.get_bone_rest(lower).origin.length()
	var shoulder := elbow + elbow.direction_to(shoulder_anchor) * upper_length
	var parent_rest := _skeleton.get_bone_global_rest(_skeleton.get_bone_parent(upper))
	var rest := _skeleton.get_bone_rest(upper).origin
	_skeleton.set_bone_pose_position(upper, rest.lerp(parent_rest.affine_inverse() * _skeleton.to_local(shoulder), weight))
	var pole := _skeleton.to_local(elbow)
	if weight >= 1.0:
		return pole
	return _elbow_pole(wrist, ik.root_bone, reload_pole).lerp(pole, weight)


func _elbow_pole(wrist: Transform3D, arm: StringName, rest_pole: Vector3) -> Vector3:
	var shoulder := _skeleton.get_bone_global_rest(_skeleton.find_bone(arm)).origin
	var axis := (_skeleton.to_local(wrist.origin) - shoulder).normalized()
	var outward := (rest_pole - shoulder).slide(axis).normalized()
	var wrist_bend := (_skeleton.global_basis.inverse() * -wrist.basis.y).slide(axis).normalized()
	# Wrist roll can help shape the bend, but never flip it across the arm.
	return shoulder + axis * 0.18 + (outward + wrist_bend * 0.35).normalized() * 0.32


func follow_grenade(place: Transform3D, source: GrenadeModel, pin_weight: float, grip_weight: float, held: bool) -> void:
	var camera := get_parent() as Camera3D
	_sleeve_bend.free_support_hand = 0.0
	if _weapon_kind != -1:
		for arm: StringName in [&"LeftUpperArm", &"RightUpperArm"]:
			var upper := _skeleton.find_bone(arm)
			_skeleton.set_bone_pose_position(upper, _skeleton.get_bone_rest(upper).origin)
		_set_grip(PistolWeapon.Kind.PISTOL)
		_weapon_kind = -1
		_right_ik.magnet = GRENADE_RIGHT_ELBOW
		_left_ik.magnet = GRENADE_LEFT_ELBOW
	_view_materials.set_pullback(0.0)
	# Keep first-person sleeves below the eye with both wrists in reach of the ring.
	position = Vector3(0.0, -1.30, -0.13)
	if _grenade == null or _grenade.kind != source.kind:
		if _grenade != null:
			_grenade.hide()
			_grenade.queue_free()
		_grenade = GrenadeModel.create(source.kind)
		add_child(_grenade)
		for part: GeometryInstance3D in _grenade.find_children("*", "GeometryInstance3D", true, false):
			part.layers = PlayerViewLayers.FIRST_PERSON
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var model_pose := camera.global_transform * place
	_grenade.global_transform = model_pose.scaled_local(Vector3.ONE * GrenadeModel.GAMEPLAY_SCALE)
	_grenade.visible = held
	if held:
		_grenade.sample(source.animator.current_animation, source.animator.current_animation_position)
	_right_ik.target = model_pose * source.wrist_pose(false)
	var pin := place * source.wrist_pose(true)
	var lowered := Transform3D(Basis.from_euler(Vector3(-1.90, -0.22, 0.25)), Vector3(-0.29, -0.52, -0.31))
	_left_ik.target = camera.global_transform * lowered.interpolate_with(pin, pin_weight)
	_right_ik.magnet = _elbow_pole(_right_ik.target, &"RightUpperArm", GRENADE_RIGHT_ELBOW)
	_left_ik.magnet = _elbow_pole(_left_ik.target, &"LeftUpperArm", GRENADE_LEFT_ELBOW)
	for joint: int in FINGER_JOINTS.size():
		for side: String in ["Right", "Left"]:
			var bone := _skeleton.find_bone(side + FINGER_JOINTS[joint])
			var rest := _skeleton.get_bone_rest(bone)
			var left := side == "Left"
			var curl := GrenadeModel.finger_pose(joint, left, pin_weight if left else grip_weight)
			_skeleton.set_bone_pose_rotation(bone, rest.basis.get_rotation_quaternion() * Quaternion.from_euler(curl))
			_skeleton.set_bone_pose_position(bone, rest.origin)


func _set_grip(kind: PistolWeapon.Kind) -> void:
	_weapon_kind = kind
	for arm: StringName in [&"LeftUpperArm", &"RightUpperArm"]:
		var index := _skeleton.find_bone(arm)
		_skeleton.set_bone_pose_position(index, _skeleton.get_bone_rest(index).origin)
	var is_pistol := not PistolWeapon.uses_long_gun_pose(kind)
	var is_smg := PistolWeapon.is_smg(kind)
	var smooth_cuffs := _retarget_grip or is_pistol or is_smg or PistolWeapon.is_shotgun(kind)
	_sleeve_bend.use_pistol_sleeves = smooth_cuffs
	_sleeves.mesh = _sleeve_bend.pistol_sleeves if smooth_cuffs else _sleeve_bend.rifle_sleeves
	if is_pistol:
		_pose_fingers("Right", RIGHT_FINGERS)
		_pose_fingers("Left", LEFT_FINGERS)
		_right_ik.magnet = PISTOL_RIGHT_ELBOW
		_left_ik.magnet = PISTOL_LEFT_ELBOW
		return
	var pose := shared_grip_animation(kind)
	_rifle_left_fingers.clear()
	_foregrip_fingers.clear()
	_angled_grip_fingers.clear()
	for side in ["Left", "Right"]:
		for joint in FINGER_JOINTS:
			var bone_name: String = side + joint
			var index := _skeleton.find_bone(bone_name)
			var path := NodePath("CoolGuy/Skeleton3D:" + bone_name)
			var rotation_track := pose.find_track(path, Animation.TYPE_ROTATION_3D)
			var position_track := pose.find_track(path, Animation.TYPE_POSITION_3D)
			var rotation_key: Quaternion = pose.track_get_key_value(rotation_track, 0)
			var position_key: Vector3 = pose.track_get_key_value(position_track, 0)
			var base := Transform3D(Basis(rotation_key), position_key)
			if _retarget_grip:
				base = retarget_grip_pose(_skeleton, index, base)
			_skeleton.set_bone_pose(index, base)
			if kind == PistolWeapon.Kind.AK103:
				base *= AK103_POSE.OFFSETS.get(bone_name, Transform3D.IDENTITY)
			var authored := base
			if HK416_POSE.OFFSETS.has(bone_name):
				authored = base * HK416_POSE.OFFSETS[bone_name]
			if side == "Left":
				_rifle_left_fingers.append(base)
				if is_smg:
					authored = SMGModel.vertical_grip_fingers[bone_name]
					if _retarget_grip:
						authored = retarget_grip_pose(_skeleton, index, authored)
				_foregrip_fingers.append(authored)
				var grip_rotation: Quaternion = HK416_POSE.ANGLED_FINGERS[bone_name]
				_angled_grip_fingers.append(Transform3D(base.basis * Basis(grip_rotation), base.origin))
			else:
				if kind == PistolWeapon.Kind.SCAR_L and bone_name == "RightThumbMetacarpal":
					base.basis *= Basis(SCARLModel.THUMB_WRAP)
				_skeleton.set_bone_pose(index, authored if kind == PistolWeapon.Kind.HK416 else base)
	_right_ik.magnet = Vector3(-0.43, 0.72, -0.02)
	_left_ik.magnet = SHOTGUN_LEFT_ELBOW if PistolWeapon.is_shotgun(kind) else RIFLE_LEFT_ELBOW


func _lower_right_elbow(wrist: Vector3) -> Vector3:
	# Place the IK pole at the reachable joint on the lower side of the arm's bend plane.
	var reach := wrist - _right_shoulder
	var axis := reach.normalized()
	var distance := clampf(reach.length(), absf(_right_arm_length - _right_forearm_length) + 0.001,
		_right_arm_length + _right_forearm_length - 0.001)
	var arm_squared := _right_arm_length * _right_arm_length
	var along := (arm_squared - _right_forearm_length * _right_forearm_length + distance * distance) / (2.0 * distance)
	var bend := MP5_RIGHT_ELBOW_DIRECTION.slide(axis)
	if bend.length_squared() < 0.0001:
		bend = Vector3.LEFT.slide(axis)
	var height := sqrt(maxf(0.0, arm_squared - along * along))
	return _right_shoulder + axis * along + bend.normalized() * height


static func shared_grip_animation(kind: PistolWeapon.Kind) -> Animation:
	var library := PISTOL_LOCOMOTION
	match kind:
		PistolWeapon.Kind.DESERT_EAGLE: library = DESERT_EAGLE_GRIP.LOCOMOTION
		PistolWeapon.Kind.VECTOR: library = VECTOR_LOCOMOTION
		PistolWeapon.Kind.MP5: library = MP5_LOCOMOTION
		PistolWeapon.Kind.REMINGTON_870: library = REMINGTON_870_LOCOMOTION
		_:
			if PistolWeapon.uses_long_gun_pose(kind):
				library = RIFLE_LOCOMOTION
	return library.get_animation(&"Idle")


static func apply_rifle_fingers(skeleton: Skeleton3D, kind: PistolWeapon.Kind = PistolWeapon.Kind.AR15,
		keep_grip_offsets: bool = false) -> void:
	var pose := shared_grip_animation(kind)
	for side in ["Left", "Right"]:
		for joint in FINGER_JOINTS:
			var bone_name: String = side + joint
			var index := skeleton.find_bone(bone_name)
			if index < 0:
				continue
			var path := NodePath("CoolGuy/Skeleton3D:" + bone_name)
			var rotation_track := pose.find_track(path, Animation.TYPE_ROTATION_3D)
			var position_track := pose.find_track(path, Animation.TYPE_POSITION_3D)
			var rotation_key: Quaternion = pose.track_get_key_value(rotation_track, 0)
			var position_key: Vector3 = pose.track_get_key_value(position_track, 0)
			var finger_pose := retarget_grip_pose(skeleton, index, Transform3D(Basis(rotation_key), position_key))
			if not keep_grip_offsets:
				finger_pose.origin = skeleton.get_bone_rest(index).origin
			skeleton.set_bone_pose(index, finger_pose)


static func retarget_grip_pose(skeleton: Skeleton3D, bone: int, pose: Transform3D) -> Transform3D:
	_cache_grip_reference()
	return skeleton.get_bone_rest(bone) * _grip_source_rest[skeleton.get_bone_name(bone)].affine_inverse() * pose


static func _cache_grip_reference() -> void:
	if _grip_source_rest.is_empty():
		var model := RIFLE_GRIP_SOURCE.instantiate()
		var source := model.find_child("Skeleton3D", true, false) as Skeleton3D
		for index: int in source.get_bone_count():
			_grip_source_rest[source.get_bone_name(index)] = source.get_bone_rest(index)
		_reference_shoulder_height = source.get_bone_global_rest(source.find_bone(&"RightUpperArm")).origin.y
		model.free()


func _add_mesh(source: MeshInstance3D, mesh: Mesh, skin: Skin, source_skeleton: Skeleton3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = source.name
	part.layers = PlayerViewLayers.FIRST_PERSON
	part.mesh = mesh
	part.skin = skin
	part.skeleton = NodePath("..")
	part.transform = source_skeleton.global_transform.affine_inverse() * source.global_transform
	if _retarget_grip and mesh == source.mesh:
		for surface: int in mesh.get_surface_count():
			part.set_surface_override_material(surface, source.get_surface_override_material(surface))
	_view_materials.bind(part)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skeleton.add_child(part)
	return part


func _pose_fingers(side: String, offsets: Array[Quaternion]) -> void:
	pose_sidearm_fingers(_skeleton, _weapon_kind, side, offsets, _retarget_grip)


static func pose_sidearm_fingers(rig: Skeleton3D, kind: int, side: String, offsets: Array[Quaternion],
		retarget: bool = false) -> void:
	for joint in FINGER_JOINTS.size():
		var bone_name := side + FINGER_JOINTS[joint]
		var bone := rig.find_bone(bone_name)
		if kind == PistolWeapon.Kind.DESERT_EAGLE:
			var pose := DESERT_EAGLE_GRIP.bone_pose(bone_name)
			rig.set_bone_pose(bone, retarget_grip_pose(rig, bone, pose) if retarget else pose)
			continue
		var rest := rig.get_bone_rest(bone)
		var rotation_offset := offsets[joint]
		if kind == PistolWeapon.Kind.M1911 and bone_name == "RightIndexProximal":
			rotation_offset *= M1911Grip.INDEX_ROTATION
		rig.set_bone_pose_rotation(bone, rest.basis.get_rotation_quaternion() * rotation_offset)
		var offset: Vector3 = FINGER_POSITION_OFFSETS.get(bone_name, Vector3.ZERO)
		rig.set_bone_pose_position(bone, rest * offset)
		if kind == PistolWeapon.Kind.PISTOL and BERETTA_GRIP.FINGER_OFFSETS.has(bone_name):
			rig.set_bone_pose(bone, rig.get_bone_pose(bone) * BERETTA_GRIP.FINGER_OFFSETS[bone_name])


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
