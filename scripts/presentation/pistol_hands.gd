class_name PistolHands
extends Node3D
## Camera-relative arms built from the player's existing skin and meshes.

const ArmMesh := preload("res://scripts/presentation/pistol_arm_mesh.gd")
const BERETTA_GRIP := preload("res://assets/weapons/beretta_92fs/grip.gd")
const DESERT_EAGLE_GRIP := preload("res://assets/weapons/desert_eagle/grip.gd")
const RIFLE_LOCOMOTION := preload("res://assets/characters/cool_guy/ar15_locomotion.tres")
const VECTOR_LOCOMOTION := preload("res://assets/weapons/kriss_vector/locomotion.tres")
const MP5_LOCOMOTION := preload("res://assets/weapons/mp5/locomotion.tres")
const REMINGTON_870_LOCOMOTION := preload("res://assets/weapons/remington_870/locomotion.tres")
const HK416_POSE := preload("res://assets/weapons/hk416/grip_pose.gd")
const AK103_POSE := preload("res://assets/weapons/ak103/body_grip.gd")
const PISTOL_RIGHT_ELBOW := Vector3(-0.37, 0.74, 0.15)
const PISTOL_LEFT_ELBOW := Vector3(0.37, 0.74, 0.15)
# The Vector's right elbow is authored in the right wrist marker's space.
const VECTOR_RIGHT_ELBOW := Vector3(0.060164, -0.195254, -0.067157)
# Down and outward from the MP5's camera-relative shoulder.
const MP5_RIGHT_ELBOW_DIRECTION := Vector3(-0.2, -1.0, -0.15)
# The view rig uses its own support elbow pole to match the camera-relative shoulder.
const RIFLE_LEFT_ELBOW := Vector3(0.40, 0.82, 0.22)
const SHOTGUN_LEFT_ELBOW := Vector3(0.45, 0.71, 0.20)
const PISTOL_SHOULDER_SHIFT := 0.07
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
var _body_hands: MeshInstance3D
var _body_sweater: MeshInstance3D
var _sleeves: MeshInstance3D
var _right_ik: SkeletonIK3D
var _left_ik: SkeletonIK3D
var _right_shoulder := Vector3.ZERO
var _right_arm_length := 0.0
var _right_forearm_length := 0.0
var _hk_arm_pose := preload("res://scripts/presentation/hk416_arm_pose.gd").new()
var _sleeve_bend: ArmMesh
var _weapon_kind := PistolWeapon.Kind.PISTOL
var _view_materials := WeaponViewMaterials.new()
var _rifle_left_fingers: Array[Transform3D] = []
var _foregrip_fingers: Array[Transform3D] = []
var _angled_grip_fingers: Array[Transform3D] = []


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
	_add_mesh(body_hands, body_hands.mesh, body_hands.skin, source)
	_sleeve_bend = ArmMesh.new()
	var sleeve_skin := body_sweater.skin.duplicate() as Skin if body_sweater.skin != null else null
	_sleeve_bend.build_sleeves(body_sweater, _skeleton, sleeve_skin)
	_sleeves = _add_mesh(body_sweater, _sleeve_bend.pistol_sleeves, sleeve_skin, source)
	_pose_fingers("Right", RIGHT_FINGERS)
	_pose_fingers("Left", LEFT_FINGERS)
	_right_ik = _add_ik("Right", PISTOL_RIGHT_ELBOW)
	_left_ik = _add_ik("Left", PISTOL_LEFT_ELBOW)
	_right_shoulder = _skeleton.get_bone_global_rest(_skeleton.find_bone(&"RightUpperArm")).origin
	_right_arm_length = _skeleton.get_bone_rest(_skeleton.find_bone(&"RightLowerArm")).origin.length()
	_right_forearm_length = _skeleton.get_bone_rest(_skeleton.find_bone(&"RightHand")).origin.length()
	_hk_arm_pose.active = false
	_skeleton.add_child(_hk_arm_pose)
	# Skeleton modifiers run in child order, so the sleeves use the solved pose.
	_skeleton.add_child(_sleeve_bend)


func set_drawn(drawn: bool) -> void:
	visible = drawn
	var body_layer := PlayerViewLayers.EXTERNAL_BODY if drawn else 1
	_body_hands.layers = body_layer
	_body_sweater.layers = body_layer
	_right_ik.active = drawn
	_left_ik.active = drawn
	if not drawn:
		_hk_arm_pose.active = false
	_sleeve_bend.active = drawn


func follow(weapon: PistolWeapon, pullback: float = 0.0, inspection_weight: float = 0.0) -> void:
	_view_materials.set_pullback(pullback)
	if weapon.kind != _weapon_kind:
		_set_grip(weapon.kind)
	var rifle := PistolWeapon.uses_long_gun_pose(_weapon_kind)
	var camera := get_parent() as Camera3D
	var center := camera.to_local(weapon.motion.global_position)
	var reload_weight := weapon.get_reload_hand_weight()
	_hk_arm_pose.active = weapon.kind == PistolWeapon.Kind.HK416
	if _hk_arm_pose.active:
		_hk_arm_pose.model = (weapon as HK416Weapon).model
		_hk_arm_pose.grip_weight = (1.0 - reload_weight) * (1.0 - pullback)
	# Keep the sleeves below the view and the two wrists within arm's reach.
	if rifle:
		position = Vector3(center.x * 0.76, center.y - 1.12, center.z + 0.10)
		if _weapon_kind in [PistolWeapon.Kind.HK416, PistolWeapon.Kind.SCAR_L, PistolWeapon.Kind.AK103]:
			# Let the hands lift the long magazine while the elbows stay below the camera.
			position.y -= 0.085 * reload_weight
		elif PistolWeapon.is_shotgun(_weapon_kind):
			position.z -= 0.10 + 0.085 * weapon.motion.ads_weight
			position.y -= 0.23 * weapon.motion.ads_weight
	else:
		position = Vector3(center.x * 0.68, center.y - 1.18, center.z + 0.30)
		position.z += _sleeve_bend.limit_pistol_shoulder_shift(PISTOL_SHOULDER_SHIFT,
			camera.global_basis.z, weapon.left_hand_grip.global_position, weapon.right_hand_grip.global_position)
	# Let the wrists come back toward the shoulders instead of carrying the
	# whole arm rig backward with them. The existing elbow poles guide the bend.
	position.z -= 0.065 * pullback
	var inspection_shift := RIFLE_INSPECTION_SHOULDER_SHIFT if rifle else SIDEARM_INSPECTION_SHOULDER_SHIFT
	position += inspection_shift * inspection_weight
	_right_ik.target = weapon.right_hand_grip.global_transform.orthonormalized()
	if _weapon_kind in [PistolWeapon.Kind.MP5, PistolWeapon.Kind.SCAR_L, PistolWeapon.Kind.AK103] or PistolWeapon.is_shotgun(_weapon_kind):
		_right_ik.magnet = _lower_right_elbow(_skeleton.to_local(_right_ik.target.origin))
	elif _weapon_kind == PistolWeapon.Kind.VECTOR:
		_right_ik.magnet = _skeleton.to_local(_right_ik.target * VECTOR_RIGHT_ELBOW)
	var support_target := weapon.left_hand_grip.global_transform.orthonormalized().interpolate_with(
		weapon.get_reload_hand_target(), reload_weight)
	# Release the support hand and lower it below the camera during inspection.
	support_target.origin += camera.global_basis * (INSPECTION_SUPPORT_DROP * inspection_weight)
	_left_ik.target = support_target
	_hk_arm_pose.support_target = support_target
	if not rifle:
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
			var pose := _rifle_left_fingers[joint]
			var grip_pose := pose
			match grip:
				HK416Model.Module.FOREGRIP: grip_pose = _foregrip_fingers[joint]
				HK416Model.Module.ANGLED_GRIP: grip_pose = _angled_grip_fingers[joint]
				HK416Model.Module.HAND_STOP: grip_pose = HK416_POSE.HAND_STOP_FINGERS[bone_name]
			if grip != 0:
				pose = grip_pose.interpolate_with(pose, reload_weight)
			pose.basis *= Basis(Vector3.RIGHT, curl * reload_weight)
			_skeleton.set_bone_pose(bone, pose)


func _set_grip(kind: PistolWeapon.Kind) -> void:
	_weapon_kind = kind
	var is_pistol := not PistolWeapon.uses_long_gun_pose(kind)
	var is_smg := PistolWeapon.is_smg(kind)
	var smooth_cuffs := is_pistol or is_smg or PistolWeapon.is_shotgun(kind)
	_sleeve_bend.use_pistol_sleeves = smooth_cuffs
	_sleeves.mesh = _sleeve_bend.pistol_sleeves if smooth_cuffs else _sleeve_bend.rifle_sleeves
	if is_pistol:
		_pose_fingers("Right", RIGHT_FINGERS)
		_pose_fingers("Left", LEFT_FINGERS)
		_right_ik.magnet = PISTOL_RIGHT_ELBOW
		_left_ik.magnet = PISTOL_LEFT_ELBOW
		return
	var library := RIFLE_LOCOMOTION
	match kind:
		PistolWeapon.Kind.VECTOR: library = VECTOR_LOCOMOTION
		PistolWeapon.Kind.MP5: library = MP5_LOCOMOTION
		PistolWeapon.Kind.REMINGTON_870: library = REMINGTON_870_LOCOMOTION
	var pose := library.get_animation(&"Idle")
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
			_skeleton.set_bone_pose_rotation(index, pose.track_get_key_value(rotation_track, 0))
			_skeleton.set_bone_pose_position(index, pose.track_get_key_value(position_track, 0))
			var base := _skeleton.get_bone_pose(index)
			if kind == PistolWeapon.Kind.AK103:
				base *= AK103_POSE.OFFSETS.get(bone_name, Transform3D.IDENTITY)
			var authored := base
			if HK416_POSE.OFFSETS.has(bone_name):
				authored = base * HK416_POSE.OFFSETS[bone_name]
			if side == "Left":
				_rifle_left_fingers.append(base)
				_foregrip_fingers.append(SMGModel.vertical_grip_fingers[bone_name] if is_smg else authored)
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


func _add_mesh(source: MeshInstance3D, mesh: Mesh, skin: Skin, source_skeleton: Skeleton3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = source.name
	part.layers = PlayerViewLayers.FIRST_PERSON
	part.mesh = mesh
	part.skin = skin
	part.skeleton = NodePath("..")
	part.transform = source_skeleton.global_transform.affine_inverse() * source.global_transform
	_view_materials.bind(part)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skeleton.add_child(part)
	return part


func _pose_fingers(side: String, offsets: Array[Quaternion]) -> void:
	for joint in FINGER_JOINTS.size():
		var bone_name := side + FINGER_JOINTS[joint]
		var bone := _skeleton.find_bone(bone_name)
		if _weapon_kind == PistolWeapon.Kind.DESERT_EAGLE:
			_skeleton.set_bone_pose(bone, DESERT_EAGLE_GRIP.bone_pose(bone_name))
			continue
		var rest := _skeleton.get_bone_rest(bone)
		var rotation_offset := offsets[joint]
		if _weapon_kind == PistolWeapon.Kind.M1911 and bone_name == "RightIndexProximal":
			rotation_offset *= M1911Grip.INDEX_ROTATION
		_skeleton.set_bone_pose_rotation(bone, rest.basis.get_rotation_quaternion() * rotation_offset)
		var offset: Vector3 = FINGER_POSITION_OFFSETS.get(bone_name, Vector3.ZERO)
		_skeleton.set_bone_pose_position(bone, rest * offset)
		if _weapon_kind == PistolWeapon.Kind.PISTOL and BERETTA_GRIP.FINGER_OFFSETS.has(bone_name):
			_skeleton.set_bone_pose(bone, _skeleton.get_bone_pose(bone) * BERETTA_GRIP.FINGER_OFFSETS[bone_name])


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
