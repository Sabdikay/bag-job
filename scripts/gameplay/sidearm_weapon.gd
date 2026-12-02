extends PistolWeapon

@onready var _sidearm := pistol as SidearmAction
@onready var _modular_action := pistol as ModularSidearmAction
var _reload_wrist := Transform3D.IDENTITY
var _remote_empty_reload := false


func _ready() -> void:
	right_hand_grip.transform = _sidearm.firing_grip
	left_hand_grip.transform = _sidearm.support_grip
	super._ready()
	var frame := pistol.get_node(^"Model/Frame")
	right_hand_grip.reparent(frame, false)
	left_hand_grip.reparent(frame, false)


func deactivate() -> void:
	super.deactivate()
	_sidearm.fit_reload_wrist(-1.0, false, Transform3D.IDENTITY, Vector3.INF)


func get_available_modules() -> int:
	return _modular_action.get_available_modules() if _modular_action != null else 0


func get_module_mask() -> int:
	return _modular_action.get_module_mask() if _modular_action != null else 0


func set_modules(mask: int) -> void:
	mask &= get_available_modules()
	if _modular_action == null or get_module_mask() == mask:
		return
	var reloading := pistol.is_reloading()
	_modular_action.set_modules(mask)
	if reloading and not pistol.is_reloading():
		cocking_audio.stop()
		loading_audio.stop()
	shot_audio.bus = &"SuppressedShots" if _modular_action.suppressor.visible else &"SFX"
	var mount := get_parent() as PistolAim
	if mount != null:
		mount.refresh_weapon_markers(self)


func get_view_muzzle() -> Node3D:
	if _modular_action != null and _modular_action.suppressor.visible:
		return _modular_action.suppressed_tip
	return super.get_view_muzzle()


func get_shot_noise_scale() -> float:
	if _modular_action != null and _modular_action.suppressor.visible:
		return SUPPRESSED_NOISE_SCALE
	return super.get_shot_noise_scale()


func _get_bore_start(muzzle: Vector3, direction: Vector3, eye: Vector3) -> Vector3:
	if _modular_action != null:
		muzzle -= direction * _modular_action.get_muzzle_extension()
	return super._get_bore_start(muzzle, direction, eye)


func get_reload_hand_weight() -> float:
	return _sidearm.reload_weight(get_magazine_reload_time(), uses_empty_reload())


func get_reload_hand_target() -> Transform3D:
	return (pistol.global_transform * _reload_wrist).orthonormalized()


func uses_empty_reload() -> bool:
	return pistol.anim.current_animation == &"ReloadEmpty" if is_active() else _remote_empty_reload


func sample_sidearm_reload(time: float, empty: bool) -> void:
	sample_remote_reload(time)
	_remote_empty_reload = empty
	_sidearm.sample_presentation(time, empty)


func sync_hand_grips(pocket: Vector3 = Vector3.INF) -> void:
	_reload_wrist = _sidearm.fit_reload_wrist(get_magazine_reload_time(), uses_empty_reload(), pistol.global_transform, pocket)
