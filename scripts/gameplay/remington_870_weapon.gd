class_name Remington870Weapon
extends PistolWeapon

const SHELL := preload("res://assets/weapons/remington_870/shell.glb")
const Action := Remington870Model.Action

@onready var model := _grips as Remington870Model
@onready var tuning := profile as Remington870Profile
@onready var _ejection: Marker3D = model.get_node(^"Ejection")
@onready var _flash: AR15MuzzleFlash = model.get_node(^"Muzzle/Flash")
@onready var _pump_forward_audio: AudioStreamPlayer3D = $PumpForwardAudio
@onready var _eject_audio: AudioStreamPlayer3D = $EjectAudio
@onready var _equip_audio: AudioStreamPlayer3D = $EquipAudio
@onready var _dry_audio: AudioStreamPlayer3D = $DryAudio

var ammo := 0
var _action: Action = Action.READY
var _progress := 0.0
var _pump_duration := 0.0
var _shell_duration := 0.0
var _interrupt_point := 0.0
var _trigger_queued := false
var _reload_queued := false
var _stow_queued := false
var _available := false
var _pellet_random := RandomNumberGenerator.new()


func _ready() -> void:
	super._ready()
	ammo = tuning.capacity
	shot_range = tuning.shot_range
	model.sample(Action.READY, 0.0)


func activate(actor: CharacterBody3D) -> void:
	super.activate(actor)
	_available = true
	ammo = tuning.capacity
	ammo_changed.emit(ammo, tuning.capacity)
	_start_action(Action.DRAW)


func deactivate() -> void:
	super.deactivate()
	_trigger_queued = false
	_reload_queued = false
	_stow_queued = false
	_available = false
	_start_action(Action.READY)
	_flash.clear()
	for player: AudioStreamPlayer3D in [_pump_forward_audio, _eject_audio, _equip_audio, _dry_audio]:
		player.stop()


func capture_travel_state() -> TravelState:
	var state := TravelState.new(kind, ammo, false)
	state.module_mask = get_module_mask()
	return state


func restore_travel_state(state: TravelState) -> void:
	if state.module_mask >= 0:
		set_modules(state.module_mask)
	ammo = clampi(state.ammo, 0, tuning.capacity)
	ammo_changed.emit(ammo, tuning.capacity)


func get_magazine_capacity() -> int:
	return tuning.capacity


func get_available_modules() -> int:
	return Remington870Model.MODULES


func get_module_mask() -> int:
	return model.module_mask


func set_modules(mask: int) -> void:
	var before := get_module_mask()
	model.set_modules(mask)
	if (before ^ get_module_mask()) & HK416Model.Module.REFLEX:
		var mount := get_parent() as PistolAim
		if mount != null:
			mount.refresh_weapon_markers(self)


func get_pump_duration() -> float:
	var duration_scale := tuning.moe_pump_duration_scale if get_module_mask() & Remington870Model.MOE_FORE_END else 1.0
	return tuning.pump_duration * duration_scale


func get_shell_duration() -> float:
	var duration_scale := tuning.carrier_shell_duration_scale if get_module_mask() & Remington870Model.SHELL_CARRIER else 1.0
	return tuning.shell_duration * duration_scale


func get_ads_sight() -> Marker3D:
	return model.reflex_aim if get_module_mask() & HK416Model.Module.REFLEX else super.get_ads_sight()


func get_reflex_sight() -> ReflexSight:
	return model.reflex_sight if get_module_mask() & HK416Model.Module.REFLEX else null


func get_ads_entry_time_scale() -> float:
	return tuning.ads_entry_scale


func get_reload_view_lift() -> float:
	return 0.0


func get_view_action_pose() -> Transform3D:
	return model.view_pose


func get_reload_hand_target() -> Transform3D:
	return (model.global_transform * model.load_pose).orthonormalized()


func get_reload_hand_weight() -> float:
	return model.load_weight


func set_action_available(available: bool) -> void:
	if _available == available:
		return
	_available = available
	if not available:
		_trigger_queued = false
		_cancel_reload()
	elif _action == Action.READY:
		_start_action(Action.DRAW)


func has_animated_stow() -> bool:
	return true


func begin_stow() -> void:
	_stow_queued = true
	_trigger_queued = false
	_cancel_reload()
	if _action == Action.READY:
		_start_action(Action.STOW)


func resume_from_stow() -> void:
	_stow_queued = false
	_start_action(Action.DRAW)


func pull_trigger() -> void:
	if not multiplayer.is_server() or not is_active() or not _available or _stow_queued:
		return
	_trigger_queued = true
	_cancel_reload()


func reload() -> void:
	if not multiplayer.is_server() or not is_active() or not _available or _stow_queued:
		return
	if _action == Action.LOAD or _reload_queued:
		_cancel_reload()
	elif ammo < tuning.capacity:
		_reload_queued = true


func get_action_sample() -> Vector3:
	return Vector3(_action, _progress, _interrupt_point)


func sample_remote_action(sample: Vector3, delta: float) -> void:
	var action := int(sample.x) as Action
	if action != _action or (action == Action.LOAD and sample.y < _progress - 0.5):
		_start_action(action)
		_progress = sample.y
	else:
		_progress = clampf(_progress + delta / _action_duration(), sample.y, minf(sample.y + 0.09, 1.0))
	model.sample(_action, _progress, sample.z)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not is_active():
		return
	if _action != Action.READY and _action != Action.STOWED:
		var previous := _progress
		_progress = minf(1.0, previous + delta / _action_duration())
		model.sample(_action, _progress, _interrupt_point)
		_play_action_events(previous)
		if _progress == 1.0:
			_finish_action()
	if _action != Action.READY:
		return
	if _stow_queued:
		_start_action(Action.STOW)
	elif _trigger_queued:
		_trigger_queued = false
		if _available and is_visible_in_tree():
			_fire()
	elif _reload_queued and _available:
		_reload_queued = false
		_start_action(Action.LOAD)


func _start_action(action: Action) -> void:
	_action = action
	_progress = 0.0
	model.sample(action, 0.0, _interrupt_point)
	if action == Action.PUMP:
		# Keep an ongoing stroke on the timing it started with.
		_pump_duration = get_pump_duration()
		var pump_pitch := tuning.pump_duration / _pump_duration
		cocking_audio.pitch_scale = pump_pitch
		_pump_forward_audio.pitch_scale = pump_pitch
	elif action == Action.LOAD:
		_shell_duration = get_shell_duration()
	if action == Action.DRAW or action == Action.STOW:
		_equip_audio.pitch_scale = 1.0 if action == Action.DRAW else 0.85
		_equip_audio.play()


func _action_duration() -> float:
	match _action:
		Action.DRAW: return tuning.draw_duration
		Action.PUMP: return _pump_duration
		Action.LOAD: return _shell_duration
		Action.RECOVER: return tuning.reload_recovery
		Action.STOW: return tuning.stow_duration
	return 1.0


func _finish_action() -> void:
	if _action == Action.STOW:
		_start_action(Action.STOWED)
		stowed.emit()
	elif _action == Action.LOAD and ammo < tuning.capacity:
		_start_action(Action.LOAD)
	else:
		_start_action(Action.READY)


func _cancel_reload() -> void:
	_reload_queued = false
	if _action == Action.LOAD:
		_interrupt_point = _progress
		_start_action(Action.RECOVER)


func _play_action_events(previous: float) -> void:
	if _action == Action.LOAD and _crossed(previous, Remington870Model.SHELL_SEATED):
		ammo += 1
		ammo_changed.emit(ammo, tuning.capacity)
		loading_audio.play()
	elif _action == Action.PUMP:
		if _crossed(previous, Remington870Model.PUMP_BACK):
			cocking_audio.play()
			motion.add_handling_impulse(Vector3(0.0, -0.08, 0.22), Vector3(-0.65, 0.0, 0.35))
		if _crossed(previous, Remington870Model.SHELL_EJECT):
			_on_shell_ejected(_ejection.global_transform)
			_eject_audio.play()
		if _crossed(previous, Remington870Model.PUMP_FORWARD):
			_pump_forward_audio.play()
			motion.add_handling_impulse(Vector3(0.0, 0.09, -0.25), Vector3(0.72, 0.0, -0.40))


func _crossed(previous: float, boundary: float) -> bool:
	return previous < boundary and _progress >= boundary


func _fire() -> void:
	if ammo == 0:
		_dry_audio.play()
		return
	ammo -= 1
	ammo_changed.emit(ammo, tuning.capacity)
	_fire_from_view(get_view_muzzle().global_transform)
	_flash.burst(1.22)
	_start_action(Action.PUMP)


func _get_bore_start(muzzle: Vector3, direction: Vector3, eye: Vector3) -> Vector3:
	var depth := (muzzle - eye).dot(direction) if eye.is_finite() else 0.0
	var barrel_depth := (muzzle - iron_sight.global_position).dot(direction)
	return muzzle - direction * maxf(depth, barrel_depth)


func _get_shot_directions(center: Vector3) -> Array[Vector3]:
	return _get_pellet_directions(center, tuning.pellet_count, tuning.spread_degrees, _pellet_random)


func _setup_casing_resources() -> void:
	super._setup_casing_resources()
	_casing_shape.radius = 0.010
	_casing_shape.height = 0.061


func _create_casing_visual() -> Node3D:
	return SHELL.instantiate() as Node3D
