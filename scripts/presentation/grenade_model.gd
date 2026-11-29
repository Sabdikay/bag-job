class_name GrenadeModel
extends Node3D
## Shared visual for the rack, dealer, hands and thrown body.

enum Kind { FRAG, SMOKE, FLASH }
const LABELS: Array[String] = ["Frag", "Smoke", "Flash"]
const MODELS: Array[PackedScene] = [
	preload("res://assets/weapons/cartoon_grenades/he_grenade.glb"),
	preload("res://assets/weapons/cartoon_grenades/smoke_grenade.glb"),
	preload("res://assets/weapons/cartoon_grenades/flashbang.glb"),
]
# Bounds are the authored body and cap, with the traveling pin and lever excluded.
const BODY_SIZE: Array[Vector2] = [Vector2(0.064, 0.086), Vector2(0.063, 0.138), Vector2(0.046, 0.136)]
const BODY_BOTTOM: Array[float] = [-0.0315, -0.0604, -0.06]
const GAMEPLAY_SCALE := 1.27
const PIN_PULL_TIME := 0.6
const PIN_CLEARS_TIME := 0.4
const PIN_STOW_TIME := 0.48
# Start the scrape ahead of the click recorded 70 ms into the clip.
const PIN_SOUND_START_TIME := PIN_CLEARS_TIME - 0.07
const LEVER_RELEASE_TIME := 0.1
const PIN_PULL_SOUND := preload("res://assets/audio/grenades/pin_pull.wav")
const LEVER_RELEASE_SOUND := preload("res://assets/audio/grenades/lever_release.wav")
const GRIP_CURL: Array[float] = [
	24.5, 45.5, 35.0, 38.5, 56.0, 42.0, 42.0, 59.5, 45.5,
	40.6, 56.0, 42.0, 38.5, 52.5, 38.5,
]
# CoolGuy's thumb and index pads meet here in wrist space.
const PINCH_CONTACT := Vector3(0.0484, 0.0793, 0.0241)
const PINCH_EULER: Array[Vector3] = [
	Vector3(-36, 20, 17), Vector3(-9, -8, -11), Vector3(-9, -5, -14),
	Vector3(-47, 0, -6), Vector3(-31, 1, 0), Vector3(-11, 0, 1),
]
const FOLDED_FINGER := Vector3(-43, -66, -37)

var kind: int
var animator: AnimationPlayer
var lever: MeshInstance3D
var pin: MeshInstance3D
var ring: MeshInstance3D
var _rig: Skeleton3D
var _right_hand: int
var _left_hand: int
var _ring_bone: int


static func create(grenade_kind: int) -> GrenadeModel:
	var model := GrenadeModel.new()
	model.name = "GrenadeModel"
	model.kind = grenade_kind
	model.add_child(MODELS[grenade_kind].instantiate())
	return model


static func play_foley(parent: Node3D, clip: AudioStream, gain_db: float) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.name = clip.resource_path.get_file().get_basename()
	sound.stream = clip
	sound.bus = &"SFX"
	sound.volume_db = gain_db
	sound.unit_size = 0.85
	sound.max_distance = 9.0
	parent.add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()


static func finger_pose(joint: int, left: bool, weight: float) -> Vector3:
	if left:
		var pinch := PINCH_EULER[joint] if joint < PINCH_EULER.size() else Vector3(FOLDED_FINGER[joint % 3], 0, 0)
		return pinch * (PI / 180.0 * weight)
	return Vector3(deg_to_rad(lerpf(4.0, -GRIP_CURL[joint], weight)), 0, 0)


func _ready() -> void:
	animator = find_child("AnimationPlayer", true, false) as AnimationPlayer
	_rig = find_child("Skeleton3D", true, false) as Skeleton3D
	lever = find_child("GrenadeLever", true, false) as MeshInstance3D
	pin = find_child("GrenadePin", true, false) as MeshInstance3D
	ring = find_child("GrenadeRing", true, false) as MeshInstance3D
	_right_hand = _rig.find_bone(&"HandIK_R")
	_left_hand = _rig.find_bone(&"HandIK_L")
	_ring_bone = _rig.find_bone(&"Ring")
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	sample(&"Idle", 0.0)


func sample(clip: StringName, seconds: float) -> void:
	var switching := animator.current_animation != clip
	if switching or not is_equal_approx(animator.current_animation_position, seconds):
		if switching:
			animator.play(clip)
		animator.seek(minf(seconds, animator.current_animation_length), true)
	var show_pin := clip == &"Idle" or (clip == &"PullPin" and seconds < PIN_STOW_TIME)
	pin.visible = show_pin
	ring.visible = show_pin
	lever.visible = clip != &"Release" or seconds < LEVER_RELEASE_TIME


func wrist_pose(left: bool) -> Transform3D:
	var model_from_rig := global_transform.affine_inverse() * _rig.global_transform
	var palm := (model_from_rig * _rig.get_bone_global_pose(_left_hand if left else _right_hand)).orthonormalized()
	var inward := palm.basis.z
	var fingers := palm.basis.y
	# CoolGuy's hand +Z points toward the thumb, while the prop's +Z is the palm normal.
	var wrist_basis := Basis(inward, fingers, -palm.basis.x) if left else Basis(-inward, fingers, palm.basis.x)
	if left:
		# Approach the ring across the body with the back of the hand up.
		wrist_basis = Basis(Vector3.UP, deg_to_rad(67.0)) * wrist_basis * Basis(Vector3.UP, deg_to_rad(-110.0))
		var animated_ring := model_from_rig * _rig.get_bone_global_pose(_ring_bone) * ring.transform
		var ring_center := (animated_ring * ring.get_aabb().get_center()) * GAMEPLAY_SCALE
		return Transform3D(wrist_basis, ring_center - wrist_basis * PINCH_CONTACT)
	var palm_depth := BODY_SIZE[kind].x * GAMEPLAY_SCALE * 0.5 + 0.009
	var contact := palm.origin.slide(inward) * GAMEPLAY_SCALE - inward * palm_depth
	var wrist := contact - fingers * 0.057
	return Transform3D(wrist_basis, wrist)


func lever_transform() -> Transform3D:
	var attachment := lever.get_parent() as BoneAttachment3D
	if attachment != null:
		attachment.on_skeleton_update()
	return lever.global_transform
