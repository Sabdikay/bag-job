class_name AnimatedPlayerVisual
extends Node3D
## Authored animation and garment hooks for Bag Job's player and driver rigs.

const JUMP_PREP := 0.18
const LAND_RECOVERY := 0.22
const WEAPON_ARM_BONES: Array[StringName] = [
	&"LeftShoulder", &"LeftUpperArm", &"LeftLowerArm", &"LeftHand",
	&"RightShoulder", &"RightUpperArm", &"RightLowerArm", &"RightHand",
]

@onready var animator := find_child("AnimationPlayer", true, false) as AnimationPlayer
@export var garment_mesh: String
@export var torso_overlay_mesh: String
@export var wrist_accessory_mesh: String
@export var grenade_pin_time := HeistRobberVisual.GRENADE_PIN_FRAME
@export var grenade_release_time := HeistRobberVisual.GRENADE_RELEASE_FRAME

@onready var garment := find_child(garment_mesh, true, false) as MeshInstance3D
@onready var torso_overlay := find_child(torso_overlay_mesh, true, false) as MeshInstance3D if not torso_overlay_mesh.is_empty() else null
@onready var wrist_accessory := find_child(wrist_accessory_mesh, true, false) as MeshInstance3D if not wrist_accessory_mesh.is_empty() else null

var _movement_time := 0.0
var _movement_clip: StringName
var _gesture: StringName
var _gesture_remaining := 0.0
var _weapon_arm_poses: Dictionary[Animation, Dictionary] = {}


func _ready() -> void:
	var phone := find_child("CH_PropPhone", true, false) as Node3D
	if phone != null:
		phone.hide()


func _soften_material(part: MeshInstance3D, roughness: float, specular: float, surfaces: Array[StringName] = []) -> void:
	for surface: int in part.mesh.get_surface_count():
		var source := part.get_active_material(surface) as BaseMaterial3D
		if source == null or (not surfaces.is_empty() and source.resource_name not in surfaces):
			continue
		var material := source.duplicate() as BaseMaterial3D
		material.roughness = maxf(material.roughness, roughness)
		material.metallic_specular = minf(material.metallic_specular, specular)
		part.set_surface_override_material(surface, material)


func movement_clip(ground_motion: StringName, relative_motion: Vector2, on_floor: bool,
		was_grounded: bool, rising: bool, delta: float) -> StringName:
	_movement_time = maxf(0.0, _movement_time - delta)
	if not on_floor:
		if was_grounded and rising:
			_movement_time = JUMP_PREP
			_movement_clip = &"JumpStart"
			return _movement_clip
		if _movement_clip == &"JumpStart" and _movement_time > 0.0:
			return _movement_clip
		_movement_clip = &"Fall"
		return _movement_clip
	if not was_grounded and _movement_clip in [&"Fall", &"JumpStart"]:
		_movement_time = LAND_RECOVERY
		_movement_clip = &"Land"
	if _movement_clip == &"Land" and _movement_time > 0.0:
		return _movement_clip
	_movement_clip = ground_motion
	if ground_motion == &"Walk_loop":
		if absf(relative_motion.x) > absf(relative_motion.y):
			return &"StrafeLeft" if relative_motion.x < 0.0 else &"StrafeRight"
		if relative_motion.y > 0.10:
			return &"WalkBack"
		if relative_motion.length() > 2.4:
			return &"Jog"
	return ground_motion


func cue_gesture(clip: StringName, duration: float = -1.0) -> void:
	_gesture = clip
	_gesture_remaining = animator.get_animation(clip).length if duration < 0.0 else duration


func gesture_clip(delta: float) -> StringName:
	_gesture_remaining = maxf(0.0, _gesture_remaining - delta)
	return _gesture if _gesture_remaining > 0.0 else &""


func reset_animation_state() -> void:
	_movement_time = 0.0
	_movement_clip = &""
	_gesture_remaining = 0.0


func match_weapon_arms(skeleton: Skeleton3D, kind: PistolWeapon.Kind, weight: float) -> void:
	var clip := PistolHands.shared_grip_animation(kind)
	if not _weapon_arm_poses.has(clip):
		var arm_rotations: Dictionary[int, Quaternion] = {}
		for bone_name: StringName in WEAPON_ARM_BONES:
			var track := clip.find_track(NodePath("CoolGuy/Skeleton3D:" + bone_name), Animation.TYPE_ROTATION_3D)
			if track < 0:
				continue
			var bone := skeleton.find_bone(bone_name)
			var rotation: Quaternion = clip.track_get_key_value(track, 0)
			var pose := Transform3D(Basis(rotation), Vector3.ZERO)
			arm_rotations[bone] = PistolHands.retarget_grip_pose(skeleton, bone, pose).basis.get_rotation_quaternion()
		_weapon_arm_poses[clip] = arm_rotations
	# Keep the authored torso and locomotion. The existing weapon IK finishes the
	# authored hold and can release the support hand for reloads and props.
	var poses := _weapon_arm_poses[clip]
	for bone: int in poses:
		var rotation := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, rotation.slerp(poses[bone], weight))


func sample_car(clip: StringName, progress: float) -> void:
	animator.play(clip)
	animator.seek(animator.get_animation(clip).length * clampf(progress, 0.0, 0.999), true)
	animator.pause()


func start_driving() -> void:
	animator.play(&"Drive", 0.10)
