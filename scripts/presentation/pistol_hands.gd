class_name PistolHands
extends Node3D
## Camera-relative arms built from the player's existing skin and meshes.

const ArmMesh := preload("res://scripts/presentation/pistol_arm_mesh.gd")
const RevolverGrip := preload("res://scripts/presentation/revolver_grip.gd")
const SmokingGrip := preload("res://scripts/presentation/smoking_grip.gd")
const ReloadHandoff := preload("res://scripts/presentation/reload_handoff.gd")
const RIFLE_LOCOMOTION := preload("res://assets/characters/cool_guy/ar15_locomotion.tres")
const RIFLE_GRIP_SOURCE := preload("res://assets/characters/cool_guy/character.glb")
const PISTOL_RIGHT_ELBOW := Vector3(-0.37, 0.74, 0.15)
const PISTOL_LEFT_ELBOW := Vector3(0.37, 0.74, 0.15)
const REVOLVER_LEFT_ELBOW := Vector3(0.11, 0.82, -0.22)
const REVOLVER_FIRING_ARM_BEND := Vector3(-0.74, -1.0, -0.10)
const RIFLE_RIGHT_ELBOW := Vector3(-0.43, 0.72, -0.02)
const RIFLE_LEFT_ELBOW := Vector3(0.40, 0.82, 0.22)
const GRENADE_RIGHT_ELBOW := Vector3(-0.41, 1.07, -0.08)
const GRENADE_LEFT_ELBOW := Vector3(0.44, 1.01, -0.03)
const PISTOL_SHOULDER_SHIFT := 0.07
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
var _sleeves: MeshInstance3D
var _right_ik: SkeletonIK3D
var _left_ik: SkeletonIK3D
var _sleeve_bend: ArmMesh
var _weapon_kind: int = PistolWeapon.Kind.PISTOL
var _grenade: GrenadeModel
var _view_materials := WeaponViewMaterials.new()
var _rifle_left_fingers: Array[Quaternion] = []
var _tracksuit := false
static var _rifle_source_rest: Dictionary[StringName, Quaternion] = {}


func setup(source: Skeleton3D, body_hands: MeshInstance3D, body_sweater: MeshInstance3D, tracksuit: bool = false) -> void:
	_body_skeleton = source
	_body_hands = body_hands
	_body_sweater = body_sweater
	_tracksuit = tracksuit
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
	_sleeve_bend.tracksuit = _tracksuit
	var sleeve_skin := body_sweater.skin.duplicate() as Skin if body_sweater.skin != null else null
	_sleeve_bend.build_sleeves(body_sweater, _skeleton, sleeve_skin)
	_sleeves = _add_mesh(body_sweater, _sleeve_bend.pistol_sleeves, sleeve_skin, source)
	_pose_fingers("Right", RIGHT_FINGERS)
	_pose_fingers("Left", LEFT_FINGERS)
	_right_ik = _add_ik("Right", PISTOL_RIGHT_ELBOW)
	_left_ik = _add_ik("Left", PISTOL_LEFT_ELBOW)
	# Skeleton modifiers run in child order, so the sleeves use the solved pose.
	_skeleton.add_child(_sleeve_bend)


func set_drawn(drawn: bool) -> void:
	visible = drawn
	var body_layer := PlayerViewLayers.EXTERNAL_BODY
	if not drawn:
		body_layer |= PlayerViewLayers.UPPER_BODY
	_body_hands.layers = body_layer
	_body_sweater.layers = body_layer
	_right_ik.active = drawn
	_left_ik.active = drawn
	_sleeve_bend.active = drawn
	if not drawn and is_instance_valid(_grenade):
		_grenade.hide()


func follow(weapon: PistolWeapon, pullback: float = 0.0, sprint_weight: float = 0.0) -> void:
	if is_instance_valid(_grenade):
		_grenade.hide()
	_view_materials.set_pullback(pullback)
	if weapon.kind != _weapon_kind:
		_set_grip(weapon.kind)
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
	# Keep the sleeves below the view and the two wrists within arm's reach.
	if _weapon_kind == PistolWeapon.Kind.AR15:
		position = Vector3(center.x * 0.76, center.y - 1.12, center.z + 0.10)
		if _tracksuit:
			position.z += _sleeve_bend.limit_shoulder_shift(0.045, camera.global_basis.z,
				left_target.origin, right_target.origin)
	else:
		position = Vector3(center.x * 0.68, center.y - 1.18, center.z + 0.30)
		if weapon is RevolverWeapon:
			# Keep the rear ends of the sleeves below the camera as the gun opens.
			position = Vector3(center.x * 0.53, center.y - lerpf(1.065, 1.185, reload_weight) - 0.10 * revolver_aim,
				center.z + 0.285 + 0.030 * revolver_aim + 0.025 * reload_weight)
		position.z += _sleeve_bend.limit_shoulder_shift(PISTOL_SHOULDER_SHIFT,
			camera.global_basis.z, left_target.origin, right_target.origin)
	# Let the wrists come back toward the shoulders instead of carrying the
	# whole arm rig backward with them. The existing elbow poles guide the bend.
	position.z -= 0.065 * pullback
	var sleeve_clearance := 0.025 + 0.045 * sprint_weight
	sleeve_clearance += (0.095 if _tracksuit else 0.045) * ads * (1.0 - reload_weight)
	if _weapon_kind == PistolWeapon.Kind.AR15:
		sleeve_clearance += 0.072 * reload_weight
	if sleeve_clearance > 0.0:
		position.y -= _sleeve_bend.limit_shoulder_shift(sleeve_clearance, -camera.global_basis.y,
			left_target.origin, right_target.origin)
	global_position += _sleeve_bend.grip_reach_correction(left_target.origin, right_target.origin)
	_right_ik.target = right_target
	_left_ik.target = left_target
	var rifle := _weapon_kind == PistolWeapon.Kind.AR15
	var right_pole := RIFLE_RIGHT_ELBOW if rifle else PISTOL_RIGHT_ELBOW
	var left_pole := RIFLE_LEFT_ELBOW if rifle else PISTOL_LEFT_ELBOW
	var right_shoulder := _skeleton.get_bone_global_rest(_skeleton.find_bone(&"RightUpperArm")).origin
	if weapon is RevolverWeapon:
		right_pole = right_shoulder + REVOLVER_FIRING_ARM_BEND
		left_pole = REVOLVER_LEFT_ELBOW
		RevolverGrip.apply(_skeleton, weapon.revolver.elapsed, reload_weight)
	else:
		_pose_magazine_fingers(reload_weight)
	_right_ik.magnet = _grip_elbow(camera, right_target, _right_ik, right_pole, 1.0, 1.0 - reload_weight)
	_left_ik.magnet = _grip_elbow(camera, left_target, _left_ik, left_pole, -1.0, 1.0 - reload_weight)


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
	_left_ik.magnet = _left_ik.magnet.lerp(_skeleton.to_local(elbow), weight)


func follow_support_hand(wrist: Transform3D, weight: float) -> void:
	_left_ik.target = _left_ik.target.interpolate_with(wrist, weight)
	var elbow := _elbow_pole(wrist, &"LeftUpperArm", PISTOL_LEFT_ELBOW)
	_left_ik.magnet = _left_ik.magnet.lerp(elbow, weight)


func _pose_magazine_fingers(weight: float) -> void:
	var rifle := _weapon_kind == PistolWeapon.Kind.AR15
	for joint: int in FINGER_JOINTS.size():
		var bone := _skeleton.find_bone("Left" + FINGER_JOINTS[joint])
		var support := _skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * LEFT_FINGERS[joint]
		var magazine := support
		if joint == 0:
			magazine *= Quaternion(Vector3.BACK, deg_to_rad(20.0))
		elif joint == 1:
			magazine *= Quaternion(Vector3.RIGHT, deg_to_rad(8.0))
		var grip_pose := _rifle_left_fingers[joint] if rifle else support
		_skeleton.set_bone_pose_rotation(bone, grip_pose.slerp(magazine, weight))
		if not rifle:
			var bone_name := "Left" + FINGER_JOINTS[joint]
			var rest := _skeleton.get_bone_rest(bone)
			_skeleton.set_bone_pose_position(bone, rest * FINGER_POSITION_OFFSETS.get(bone_name, Vector3.ZERO))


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
	var is_pistol := kind != PistolWeapon.Kind.AR15
	_sleeve_bend.use_pistol_sleeves = is_pistol
	_sleeves.mesh = _sleeve_bend.pistol_sleeves if is_pistol else _sleeve_bend.rifle_sleeves
	if is_pistol:
		_pose_fingers("Right", RIGHT_FINGERS)
		_pose_fingers("Left", LEFT_FINGERS)
		_right_ik.magnet = PISTOL_RIGHT_ELBOW
		_left_ik.magnet = PISTOL_LEFT_ELBOW
		return
	apply_rifle_fingers(_skeleton, _tracksuit)
	_right_ik.magnet = RIFLE_RIGHT_ELBOW
	_left_ik.magnet = RIFLE_LEFT_ELBOW
	_rifle_left_fingers.clear()
	for joint: String in FINGER_JOINTS:
		_rifle_left_fingers.append(_skeleton.get_bone_pose_rotation(_skeleton.find_bone("Left" + joint)))


static func apply_rifle_fingers(skeleton: Skeleton3D, retarget: bool) -> void:
	var pose: Animation = RIFLE_LOCOMOTION.get_animation(&"Idle")
	if retarget and _rifle_source_rest.is_empty():
		_cache_rifle_source_rest()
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
			if retarget:
				# Transfer the authored curl to this rig's own joint proportions.
				var rest := skeleton.get_bone_rest(index)
				rotation_key = rest.basis.get_rotation_quaternion() * _rifle_source_rest[StringName(bone_name)].inverse() * rotation_key
				position_key = rest.origin
			skeleton.set_bone_pose_rotation(index, rotation_key)
			skeleton.set_bone_pose_position(index, position_key)


static func _cache_rifle_source_rest() -> void:
	var model := RIFLE_GRIP_SOURCE.instantiate()
	var source := model.find_child("Skeleton3D", true, false) as Skeleton3D
	for side: String in ["Left", "Right"]:
		for joint: String in FINGER_JOINTS:
			var bone := StringName(side + joint)
			_rifle_source_rest[bone] = source.get_bone_rest(source.find_bone(bone)).basis.get_rotation_quaternion()
	model.free()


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
		var rest := _skeleton.get_bone_rest(bone)
		_skeleton.set_bone_pose_rotation(bone, rest.basis.get_rotation_quaternion() * offsets[joint])
		var offset: Vector3 = FINGER_POSITION_OFFSETS.get(bone_name, Vector3.ZERO)
		_skeleton.set_bone_pose_position(bone, rest * offset)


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
