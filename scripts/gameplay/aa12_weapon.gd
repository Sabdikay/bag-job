class_name AA12Weapon
extends AR15Weapon

const Action := AA12Model.Action
const SHELL := preload("res://assets/weapons/remington_870/shell.glb")

@onready var model := _grips as AA12Model
@onready var tuning := profile as AA12Profile
@onready var _equip_audio: AudioStreamPlayer3D = $EquipAudio

var _reload_wrist := Transform3D.IDENTITY
var _action: Action = Action.READY
var _progress := 0.0
var _interrupted_at := 0.0
var _shot_serial := 0
var _stow_pending := false
var _available := false
var _pellet_random := RandomNumberGenerator.new()


func _ready() -> void:
	rounds_per_minute = tuning.rounds_per_minute
	magazine_capacity = tuning.capacity
	shot_range = tuning.shot_range
	spray_scale = tuning.spray_scale
	automatic = true
	super._ready()


func activate(actor: CharacterBody3D) -> void:
	super.activate(actor)
	automatic = true
	_available = true
	resume_from_stow()


func deactivate() -> void:
	super.deactivate()
	_equip_audio.stop()
	_available = false
	_stow_pending = false
	_start_action(Action.READY)
	model.clear_shot()


func capture_travel_state() -> TravelState:
	var state := super.capture_travel_state()
	state.module_mask = get_module_mask()
	return state


func restore_travel_state(state: TravelState) -> void:
	if state.module_mask >= 0:
		set_modules(state.module_mask)
	super.restore_travel_state(state)


func get_available_modules() -> int:
	return AA12Model.GRAPHITE_FINISH


func get_module_mask() -> int:
	return model.module_mask


func set_modules(mask: int) -> void:
	model.set_modules(mask)


func get_view_muzzle() -> Node3D:
	return _muzzle


func get_ads_entry_time_scale() -> float:
	return tuning.ads_entry_scale


func can_enter_ads() -> bool:
	return _action == Action.READY


func get_view_action_pose() -> Transform3D:
	return model.view_pose


func get_reload_view_lift() -> float:
	return 0.0


func get_reload_hand_weight() -> float:
	return model.load_weight


func get_reload_hand_target() -> Transform3D:
	return (model.global_transform * _reload_wrist).orthonormalized()


func sync_hand_grips(pocket: Vector3 = Vector3.INF) -> void:
	_reload_wrist = model.fit_reload_pose(model.global_transform, pocket)


func has_animated_stow() -> bool:
	return true


func begin_stow() -> void:
	_stow_pending = true
	_clear_trigger()
	match _action:
		Action.READY:
			_start_action(Action.STOW)
		Action.RELOAD:
			_interrupted_at = _progress
			_start_action(Action.RECOVER)


func resume_from_stow() -> void:
	_stow_pending = false
	_start_action(Action.DRAW)


func set_action_available(available: bool) -> void:
	if available == _available:
		return
	_available = available
	if not available:
		_clear_trigger()
		_start_action(Action.STOW if _stow_pending else Action.READY)
	elif _action == Action.READY:
		_start_action(Action.DRAW)


func pull_trigger() -> void:
	if _available and not _stow_pending:
		if _action == Action.READY:
			super.pull_trigger()
		else:
			_held = true


func reload() -> void:
	if not multiplayer.is_server() or not is_active() or not _available or _stow_pending:
		return
	if _action == Action.READY and ammo < get_magazine_capacity():
		_start_action(Action.RELOAD)


func get_action_sample() -> Vector4:
	return Vector4(_action, _progress, _interrupted_at, _shot_serial)


func sample_remote_action(sample: Vector4, delta: float) -> void:
	var action := int(sample.x) as Action
	_interrupted_at = sample.z
	if action != _action:
		_start_action(action)
	var previous := _progress
	_progress = clampf(_progress + delta / _action_duration(), sample.y, minf(sample.y + 0.06, 1.0))
	model.sample(_action, _progress, _interrupted_at)
	_play_reload_events(previous, false)
	if model.sync_shot(int(sample.w)):
		shot_audio.play()
		motion.add_recoil()
		_spawn_shell_casing(_ejection.global_transform)
		_show_muzzle_flash()


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not is_active() or (not _available and not _stow_pending):
		return
	if _action == Action.READY:
		super._physics_process(delta)
		return
	if _action == Action.STOWED:
		return
	var previous := _progress
	_progress = minf(_progress + delta / _action_duration(), 1.0)
	model.sample(_action, _progress, _interrupted_at)
	_play_reload_events(previous, true)
	if _progress < 1.0:
		return
	if _action == Action.STOW:
		_start_action(Action.STOWED)
		stowed.emit()
	else:
		_start_action(Action.STOW if _stow_pending else Action.READY)


func _clear_trigger() -> void:
	release_trigger()
	_shot_requested = false


func _start_action(action: Action) -> void:
	_action = action
	_progress = 0.0
	model.sample(_action, _progress, _interrupted_at)
	if action == Action.DRAW or action == Action.STOW:
		_equip_audio.pitch_scale = 1.0 if action == Action.DRAW else 0.85
		_equip_audio.play()
	elif action == Action.RELOAD:
		_shot_requested = false
		_reset_spray()
		_cooldown = 0.0


func _action_duration() -> float:
	match _action:
		Action.DRAW: return tuning.draw_duration
		Action.RELOAD: return tuning.reload_duration
		Action.RECOVER: return tuning.reload_recovery
		Action.STOW: return tuning.stow_duration
	return 1.0


func _play_reload_events(previous: float, authoritative: bool) -> void:
	if _action != Action.RELOAD:
		return
	if previous < AA12Model.DRUM_RELEASE and _progress >= AA12Model.DRUM_RELEASE:
		cocking_audio.play()
		motion.add_handling_impulse(Vector3(-0.08, -0.22, 0.06), Vector3(-0.48, 0.0, -0.72))
	if previous < AA12Model.DRUM_SEATED and _progress >= AA12Model.DRUM_SEATED:
		loading_audio.play()
		motion.add_handling_impulse(Vector3(0.04, 0.35, -0.14), Vector3(0.62, 0.0, 1.0))
		if authoritative:
			_finish_reload()


func _fire() -> void:
	super._fire()
	_shot_serial = (_shot_serial + 1) % 65536
	model.play_shot()


func _get_shot_directions(center: Vector3) -> Array[Vector3]:
	return _get_pellet_directions(center, tuning.pellet_count, tuning.spread_degrees, _pellet_random)


func _get_bore_start(muzzle: Vector3, direction: Vector3, eye: Vector3) -> Vector3:
	var eye_depth := (muzzle - eye).dot(direction) if eye.is_finite() else 0.0
	var port_depth := (muzzle - _ejection.global_position).dot(direction)
	return muzzle - direction * maxf(eye_depth, port_depth)


func _setup_casing_resources() -> void:
	super._setup_casing_resources()
	_casing_shape.radius = 0.010
	_casing_shape.height = 0.061


func _create_casing_visual() -> Node3D:
	return SHELL.instantiate() as Node3D
