class_name AK103Weapon
extends HK416Weapon

const DRAW_TIME := 0.32
const STOW_TIME := 0.25
const GRIP_POSE := preload("res://assets/weapons/ak103/body_grip.gd")

@onready var _ak_model := _grips as AK103Model

var _action: Tween
var _stowing := false
var _shot_serial := 0
var _handling := 0.0:
	set(value):
		_handling = value
		_ak_model.sample_pose(_handling, _reload_time)
var _reload_time := -1.0:
	set(value):
		_reload_time = value
		_ak_model.sample_pose(_handling, _reload_time)


func _ready() -> void:
	right_hand_grip.transform = GRIP_POSE.RIGHT_WRIST
	left_hand_grip.transform = GRIP_POSE.LEFT_WRIST
	super._ready()


func activate(actor: CharacterBody3D) -> void:
	super.activate(actor)
	_handling = 1.0
	resume_from_stow()


func deactivate() -> void:
	super.deactivate()
	if _action != null:
		_action.kill()
		_action = null
	_stowing = false
	_handling = 0.0
	_ak_model.reset_bolt()


func has_animated_stow() -> bool:
	return true


func begin_stow() -> void:
	_stowing = true
	_cancel_reload()
	release_trigger()
	_shot_requested = false
	_animate_handling(1.0, STOW_TIME)
	_action.tween_callback(stowed.emit)


func resume_from_stow() -> void:
	_stowing = false
	_animate_handling(0.0, DRAW_TIME)


func _animate_handling(target: float, duration: float) -> void:
	if _action != null:
		_action.kill()
	_action = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_action.tween_property(self, ^"_handling", target, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func can_enter_ads() -> bool:
	return not _stowing and _handling < 0.05 and _reload_time < 0.0


func get_ads_entry_time_scale() -> float:
	return 0.86


func get_view_action_pose() -> Transform3D:
	return _ak_model.view_pose


func get_reload_view_lift() -> float:
	return 0.115


func pull_trigger() -> void:
	if can_enter_ads():
		super.pull_trigger()


func _fire() -> void:
	if can_enter_ads():
		super._fire()
		_ak_model.play_shot()
		_shot_serial = (_shot_serial + 1) % 65536


func reload() -> void:
	if not multiplayer.is_server() or not is_active() or not can_enter_ads() or ammo >= get_magazine_capacity():
		return
	release_trigger()
	_shot_requested = false
	_reload_time = 0.0
	_reload = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel()
	_reload.tween_property(self, ^"_reload_time", AK103Model.RELOAD_END, AK103Model.RELOAD_END)
	_reload.tween_callback(_play_cocking).set_delay(AK103Model.HAND_ON_MAGAZINE)
	_reload.tween_callback(_seat_magazine).set_delay(AK103Model.MAG_SEATED)
	_reload.chain().tween_callback(_finish_reload)


func _seat_magazine() -> void:
	loading_audio.play()
	motion.add_handling_impulse(Vector3(0.0, 0.35, 0.10), Vector3(-0.16, 0.0, 0.11))


func _finish_reload() -> void:
	_reload_time = -1.0
	super._finish_reload()


func _cancel_reload() -> void:
	super._cancel_reload()
	_reload_time = -1.0


func get_reload_hand_weight() -> float:
	return AK103Model.reload_hand_weight(_reload_time)


func get_reload_hand_target() -> Transform3D:
	return (_ak_model.global_transform * _ak_model.get_reload_pose()).orthonormalized()


func get_action_sample() -> Vector3:
	return Vector3(_handling, _reload_time, _shot_serial)


func sample_remote_action(sample: Vector3) -> void:
	if _reload_time >= 0.0 and _reload_time < AK103Model.MAG_SEATED and sample.y >= AK103Model.MAG_SEATED:
		_seat_magazine()
	_handling = sample.x
	_reload_time = sample.y
	if _ak_model.sample_shot(int(sample.z)):
		motion.add_recoil()
		shot_audio.play()
		_show_muzzle_flash()
