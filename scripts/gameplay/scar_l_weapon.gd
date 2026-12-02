class_name SCARLWeapon
extends HK416Weapon

const DRAW_TIME := 0.29
const STOW_TIME := 0.22

@onready var _scar_model := _grips as SCARLModel

var _action: Tween
var _stowing := false
var _reload_wrist := Transform3D.IDENTITY
var _shot_serial := 0
var _handling := 0.0:
	set(value):
		_handling = value
		_scar_model.sample_pose(_handling, _reload_time)
var _reload_time := -1.0:
	set(value):
		_reload_time = value
		_scar_model.sample_pose(_handling, _reload_time)


func activate(actor: CharacterBody3D) -> void:
	super.activate(actor)
	_handling = 1.0
	resume_from_stow()


func deactivate() -> void:
	super.deactivate()
	_stop_action()
	_stowing = false
	_handling = 0.0
	_scar_model.reset_bolt()


func has_animated_stow() -> bool:
	return true


func begin_stow() -> void:
	_stowing = true
	_cancel_reload()
	release_trigger()
	_shot_requested = false
	_animate_handling(1.0, STOW_TIME, stowed.emit)


func resume_from_stow() -> void:
	_stowing = false
	_animate_handling(0.0, DRAW_TIME)


func _animate_handling(target: float, duration: float, completed := Callable()) -> void:
	_stop_action()
	_action = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_action.tween_property(self, ^"_handling", target, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if completed.is_valid():
		_action.tween_callback(completed)


func _stop_action() -> void:
	if _action != null:
		_action.kill()
		_action = null


func can_enter_ads() -> bool:
	return not _stowing and _handling < 0.05 and _reload_time < 0.0


func get_ads_entry_time_scale() -> float:
	return super.get_ads_entry_time_scale() * 0.88


func get_view_action_pose() -> Transform3D:
	return _scar_model.view_pose


func get_reload_view_lift() -> float:
	return 0.12


func pull_trigger() -> void:
	if not _stowing:
		super.pull_trigger()


func _fire() -> void:
	if not can_enter_ads():
		return
	super._fire()
	_scar_model.play_shot()
	_shot_serial = (_shot_serial + 1) % 65536


func reload() -> void:
	if not multiplayer.is_server() or not is_active() or not can_enter_ads() or ammo >= get_magazine_capacity():
		return
	_shot_requested = false
	_play_cocking()
	_reload_time = 0.0
	_reload = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel()
	_reload.tween_property(self, ^"_reload_time", RELOAD_DURATION, RELOAD_DURATION)
	_reload.tween_callback(_seat_magazine).set_delay(SCARLModel.MAG_SEATED)
	_reload.chain().tween_callback(_finish_reload)


func _seat_magazine() -> void:
	loading_audio.play()
	ammo = get_magazine_capacity()
	ammo_changed.emit(ammo, get_magazine_capacity())


func _finish_reload() -> void:
	_reload_time = -1.0
	_reload = null


func _cancel_reload() -> void:
	super._cancel_reload()
	_reload_time = -1.0


func get_reload_hand_weight() -> float:
	return SCARLModel.reload_hand_weight(_reload_time)


func sync_hand_grips(pocket: Vector3 = Vector3.INF) -> void:
	_reload_wrist = _scar_model.fit_reload_pose(_scar_model.global_transform, pocket)


func get_reload_hand_target() -> Transform3D:
	return (_scar_model.global_transform * _reload_wrist).orthonormalized()


func get_action_sample() -> Vector3:
	return Vector3(_handling, _reload_time, _shot_serial)


func sample_remote_action(sample: Vector3) -> void:
	if _reload_time >= 0.0 and _reload_time < SCARLModel.MAG_SEATED and sample.y >= SCARLModel.MAG_SEATED:
		loading_audio.play()
	_handling = sample.x
	_reload_time = sample.y
	if _scar_model.sample_shot(int(sample.z)):
		motion.add_recoil()
		shot_audio.play()
		_show_muzzle_flash()
