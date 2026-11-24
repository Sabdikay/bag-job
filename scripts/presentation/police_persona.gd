class_name PolicePersona
extends "res://scripts/presentation/npc_animation_showcase.gd"
## Plays the imported duty clips and drives the shared world weapon from them.

const SIDEARM := preload("res://scenes/objects/detective_revolver.tscn")
const ARMED_CLIPS: Array[StringName] = [
	&"DrawPistol", &"HolsterPistol", &"Aim", &"AimShout", &"AimWalk", &"ArmedRun",
	&"Shoot", &"Reload", &"CoverCrouch", &"CoverAim",
]

var skeleton: Skeleton3D
var gun: DetectiveRevolver
var duty_clip: StringName
var aim_direction := Vector3.ZERO
var _weapon_pose: PistolBodyAim
var _clips: Dictionary[StringName, StringName] = {}
var _shot_requested := false


func _ready() -> void:
	super._ready()
	skeleton = find_child("Skeleton3D", true, false) as Skeleton3D
	for prop: String in ["CH_PropPistol", "CH_PropMuzzle", "CH_PropMag"]:
		(find_child(prop, true, false) as Node3D).hide()
	var hand := BoneAttachment3D.new()
	hand.bone_name = &"RightHand"
	skeleton.add_child(hand)
	gun = SIDEARM.instantiate() as DetectiveRevolver
	hand.add_child(gun)
	_weapon_pose = PistolBodyAim.new()
	_weapon_pose.active = false
	skeleton.add_child(_weapon_pose)
	_weapon_pose.setup(hand, gun)
	_weapon_pose.setup_revolver(gun.revolver, gun)
	gun.hide()
	play_duty(&"Idle")


func configure_weapon(actor: CharacterBody3D, clear_shot: Callable) -> void:
	gun.activate(actor)
	gun.clear_aim = clear_shot
	gun.hide()


func _resolve_animation(requested: StringName) -> StringName:
	var clip := super._resolve_animation(requested)
	return super._resolve_animation(StringName(String(requested) + "_loop")) if clip.is_empty() else clip


func play_duty(clip: StringName) -> void:
	if duty_clip == clip and _animation_player.is_playing():
		return
	if not _clips.has(clip):
		var resolved := _resolve_animation(clip)
		if resolved.is_empty():
			push_error("Missing police animation: " + String(clip))
			return
		_clips[clip] = _prepare_animation(resolved)
	duty_clip = clip
	_animation_player.play(_clips[clip], 0.14)
	_shot_requested = clip == &"Shoot"


func duration(clip: StringName) -> float:
	return _animation_player.get_animation(_resolve_animation(clip)).length


func _process(delta: float) -> void:
	super._process(delta)
	var able := not is_dead() and not is_knocked_out() and not is_flash_blind()
	var time := _animation_player.current_animation_position
	var drawn := able and duty_clip in ARMED_CLIPS
	if duty_clip == &"DrawPistol":
		drawn = drawn and time >= 0.22
	elif duty_clip == &"HolsterPistol":
		drawn = drawn and time < 0.48
	gun.visible = drawn
	_weapon_pose.active = drawn and not duty_clip in [&"DrawPistol", &"HolsterPistol"]
	_weapon_pose.aim_direction = global_basis.z if aim_direction.is_zero_approx() else aim_direction
	_weapon_pose.ads_weight = move_toward(_weapon_pose.ads_weight,
		1.0 if duty_clip in [&"Aim", &"AimShout", &"AimWalk", &"Shoot", &"CoverAim"] else 0.0, delta * 8.0)
	if able and _shot_requested and time > 0.06:
		_shot_requested = false
		gun.pull_trigger()


func _die() -> void:
	gun.cancel_trigger()
	gun.hide()
	super._die()
