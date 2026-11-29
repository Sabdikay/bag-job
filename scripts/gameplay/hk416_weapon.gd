class_name HK416Weapon
extends AR15Weapon

const BRAKE_NOISE_SCALE := 1.3
const BRAKE_RECOIL_SCALE := Vector2(0.8, 0.8)
const COMPENSATOR_RECOIL_SCALE := Vector2(1.0, 0.7)
const FLASH_HIDER_RECOIL_SCALE := Vector2(0.9, 0.9)
const VERTICAL_GRIP_RECOIL_SCALE := 0.7
const ANGLED_GRIP_RECOIL_SCALE := 0.8
const HAND_STOP_ADS_TIME_SCALE := 0.8
const HAND_STOP_SPRINT_TO_FIRE_SCALE := 0.85
const FLASHLESS_MUZZLES := HK416Model.Module.SUPPRESSOR | HK416Model.Module.FLASH_HIDER
const BRAKE_SHOT_GAIN_DB := 4.0
const BRAKE_FLASH_SCALE := 1.25
const EXTENDED_MAGAZINE_CAPACITY := 40

@export var sprint_to_fire_time := 1.0 / 3.0

@onready var model := _grips as HK416Model
@onready var _acog := model.get_node("ACOG/Ocular") as MagnifiedSight
@onready var _scope_2x := model.get_node("Scope2X/Ocular") as MagnifiedSight
@onready var _stock_shot_volume_db := shot_audio.volume_db

var time_since_sprint: float = INF


func _ready() -> void:
	super._ready()
	_update_recoil_scales()


func get_available_modules() -> int:
	return model.available_modules


func get_module_mask() -> int:
	return model.module_mask


func set_modules(mask: int) -> void:
	var previous := model.module_mask
	model.set_modules(mask)
	if previous == model.module_mask:
		return
	if (previous ^ model.module_mask) & HK416Model.Module.EXTENDED_MAGAZINE:
		_cancel_reload()
		var capacity := get_magazine_capacity()
		ammo = mini(ammo, capacity)
		ammo_changed.emit(ammo, capacity)
	configure_shot_audio(shot_audio, _stock_shot_volume_db, model.module_mask)
	_update_recoil_scales()
	if model.module_mask & FLASHLESS_MUZZLES:
		_flash.clear()
	var mount := get_parent() as PistolAim
	if mount != null:
		mount.refresh_weapon_markers(self)


static func configure_shot_audio(audio: AudioStreamPlayer3D, stock_gain: float, modules: int) -> void:
	var muzzle := modules & HK416Model.MUZZLES
	audio.bus = &"SuppressedShots" if muzzle == HK416Model.Module.SUPPRESSOR else &"SFX"
	audio.volume_db = stock_gain + (BRAKE_SHOT_GAIN_DB if muzzle == HK416Model.Module.MUZZLE_BRAKE else 0.0)


static func get_muzzle_flash_scale(modules: int) -> float:
	if modules & FLASHLESS_MUZZLES:
		return 0.0
	return BRAKE_FLASH_SCALE if modules & HK416Model.Module.MUZZLE_BRAKE else 1.0


func get_magazine_capacity() -> int:
	if model.module_mask & HK416Model.Module.EXTENDED_MAGAZINE:
		return EXTENDED_MAGAZINE_CAPACITY
	return super.get_magazine_capacity()


func get_reload_hand_target() -> Transform3D:
	var target := super.get_reload_hand_target()
	if model.module_mask & HK416Model.Module.EXTENDED_MAGAZINE:
		target.origin += _magazine.global_basis * Vector3(0, -0.025, 0.004)
	return target


func _update_recoil_scales() -> void:
	var recoil := Vector2.ONE
	match model.module_mask & HK416Model.MUZZLES:
		HK416Model.Module.MUZZLE_BRAKE: recoil = BRAKE_RECOIL_SCALE
		HK416Model.Module.COMPENSATOR: recoil = COMPENSATOR_RECOIL_SCALE
		HK416Model.Module.FLASH_HIDER: recoil = FLASH_HIDER_RECOIL_SCALE
	# Only muzzle attachments affect straight-back travel.
	motion.rear_recoil_scale = recoil.x
	match model.module_mask & HK416Model.GRIPS:
		HK416Model.Module.FOREGRIP: recoil.y *= VERTICAL_GRIP_RECOIL_SCALE
		HK416Model.Module.ANGLED_GRIP: recoil.x *= ANGLED_GRIP_RECOIL_SCALE
	motion.recoil_scale = recoil


func get_shot_noise_scale() -> float:
	match model.module_mask & HK416Model.MUZZLES:
		HK416Model.Module.SUPPRESSOR: return SUPPRESSED_NOISE_SCALE
		HK416Model.Module.MUZZLE_BRAKE: return BRAKE_NOISE_SCALE
	return 1.0


func get_magnified_sight() -> MagnifiedSight:
	match model.module_mask & HK416Model.OPTICS:
		HK416Model.Module.ACOG: return _acog
		HK416Model.Module.SCOPE_2X: return _scope_2x
	return null


func get_ads_entry_time_scale() -> float:
	return HAND_STOP_ADS_TIME_SCALE if model.module_mask & HK416Model.Module.HAND_STOP else 1.0


func _fire() -> void:
	var ready_time := sprint_to_fire_time
	if model.module_mask & HK416Model.Module.HAND_STOP:
		ready_time *= HAND_STOP_SPRINT_TO_FIRE_SCALE
	if time_since_sprint >= ready_time or is_equal_approx(time_since_sprint, ready_time):
		super._fire()


func _show_muzzle_flash() -> void:
	var flash_scale := get_muzzle_flash_scale(model.module_mask)
	if flash_scale > 0.0:
		_flash.burst(flash_scale)


func _get_bore_start(muzzle: Vector3, direction: Vector3, eye: Vector3) -> Vector3:
	# Keep the chamber at the same point on the model when the muzzle moves forward.
	var extension := model.stock_muzzle_position.z - _muzzle.position.z
	return super._get_bore_start(muzzle - direction * extension, direction, eye)


func capture_travel_state() -> TravelState:
	var state := super.capture_travel_state()
	state.module_mask = model.module_mask
	return state


func restore_travel_state(state: TravelState) -> void:
	if state.module_mask >= 0:
		set_modules(state.module_mask)
	super.restore_travel_state(state)
