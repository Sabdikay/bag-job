class_name SidearmAction
extends PistolAction
## Muzzle flash and empty-magazine reload used by the animated sidearms.

const ReloadHandoff := preload("res://scripts/presentation/reload_handoff.gd")
@export var firing_grip := Transform3D.IDENTITY
@export var support_grip := Transform3D.IDENTITY
@export var magazine_hand_offset := Vector3(-0.026, -0.012, 0.012)
@export var slide_hand_offset := Vector3(-0.032, 0.097, 0.011)
@export var magazine_stages := Vector3(0.455, 0.545, 0.80)
@export var follow_magazine_rotation := false

@onready var frame := $Model/Frame as Node3D
@onready var _model := $Model as Node3D
@onready var _reload_magazine := $Model/Magazine as Node3D
@onready var _slide := $Model/Slide as Node3D
@onready var _magazine_home := _reload_magazine.transform
var _handoff := ReloadHandoff.new()
var _sampled_reload := false

@onready var _flash: AR15MuzzleFlash = $Muzzle/Flash/Burst


func _ready() -> void:
	super._ready()
	fired.connect(_on_flash)


func reset_state() -> void:
	super.reset_state()
	anim.advance(0.0)
	_flash.clear()


func _get_reload_clip() -> StringName:
	return _reload_animation(ammo == 0)


func _on_flash(_muzzle: Transform3D) -> void:
	_flash.burst()


func sample_presentation(time: float, empty: bool, shot_age: float = 1.0, flash_shot: bool = false) -> void:
	if flash_shot:
		_flash.light_enabled = false # The owner's view weapon already lights the room.
		_flash.burst()
	if time < 0.0 and shot_age >= 0.20 and not _sampled_reload:
		return
	var clip := _reload_animation(empty) if time >= 0.0 else (&"Shoot" if shot_age < 0.20 else &"Idle")
	if anim.current_animation != clip:
		anim.play(clip)
	# Body and guest copies sample the clip without executing firing events.
	anim.seek(time if time >= 0.0 else SHOT_TIME + shot_age, true, true)
	_sampled_reload = time >= 0.0 or shot_age < 0.20


func reload_weight(time: float, empty: bool) -> float:
	if _reload_animation(empty) == &"ReloadEmpty" and time >= 0.98:
		return smoothstep(0.98, 1.08, time) * (1.0 - smoothstep(1.18, 1.38, time))
	return smoothstep(0.0, 0.14, time) * (1.0 - smoothstep(magazine_stages.z, 0.98, time))


func fit_reload_wrist(time: float, empty: bool, weapon_pose: Transform3D, pocket: Vector3) -> Transform3D:
	if time < 0.0:
		_handoff.clear()
		return grip_in_action(false)
	var clip_name := _reload_animation(empty)
	var clip := anim.get_animation(clip_name)
	# Read the authored transform as the starting point on every sample so a
	# second draw or a repeated network sample cannot accumulate the belt offset.
	var position_track := clip.find_track(^"Model/Magazine:position", Animation.TYPE_VALUE)
	var rotation_track := clip.find_track(^"Model/Magazine:rotation_degrees", Animation.TYPE_VALUE)
	var nominal := _magazine_home
	nominal.origin = clip.value_track_interpolate(position_track, time)
	if rotation_track >= 0:
		var angles: Vector3 = clip.value_track_interpolate(rotation_track, time)
		nominal.basis = Basis.from_euler(angles * PI / 180.0)
	var wrist := support_grip
	if follow_magazine_rotation:
		wrist.basis = nominal.basis * wrist.basis
	wrist.origin = nominal * _magazine_contact()
	var magazine_wrist := _handoff.fit_magazine(_reload_magazine, _model, weapon_pose * _model.transform,
		nominal, wrist, pocket, time, magazine_stages)
	if clip_name == &"ReloadEmpty" and time >= 0.98:
		wrist.origin = _slide.transform * slide_hand_offset
		return _model.transform * wrist
	return _model.transform * magazine_wrist


func grip_in_action(firing: bool) -> Transform3D:
	return _model.transform * frame.transform * (firing_grip if firing else support_grip)


func _magazine_contact() -> Vector3:
	return magazine_hand_offset


func _reload_animation(empty: bool) -> StringName:
	return &"ReloadEmpty" if empty and anim.has_animation(&"ReloadEmpty") else &"Reload"
