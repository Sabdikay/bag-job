class_name DexVisual
extends Node3D
## Authored animation and garment hooks for Bag Job's player and driver rigs.

const GARMENT := "CH_Hoodie"
const JUMP_PREP := 0.18
const LAND_RECOVERY := 0.22

@onready var animator := find_child("AnimationPlayer", true, false) as AnimationPlayer
@onready var vest := find_child("CH_Vest", true, false) as MeshInstance3D

var _movement_time := 0.0
var _movement_clip: StringName
var _gesture: StringName
var _gesture_remaining := 0.0


func _ready() -> void:
	(find_child("CH_PropPhone", true, false) as Node3D).hide()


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


func sample_car(clip: StringName, progress: float) -> void:
	animator.play(clip)
	animator.seek(animator.get_animation(clip).length * clampf(progress, 0.0, 0.999), true)
	animator.pause()


func start_driving() -> void:
	animator.play(&"Drive", 0.10)
