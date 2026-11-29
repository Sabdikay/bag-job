class_name SMGWeapon
extends AR15Weapon

const FLASHLESS_MUZZLES := HK416Model.Module.SUPPRESSOR | HK416Model.Module.FLASH_HIDER

@export var muzzle_flash_intensity := 1.0
@onready var model := _grips as SMGModel


func get_available_modules() -> int:
	return model.available_modules


func get_module_mask() -> int:
	return model.module_mask


func set_modules(mask: int) -> void:
	var previous := model.module_mask
	model.set_modules(mask)
	if previous == model.module_mask:
		return
	var recoil := 0.9 if model.module_mask & HK416Model.Module.FLASH_HIDER else 1.0
	var grip := 0.7 if model.module_mask & HK416Model.Module.FOREGRIP else 1.0
	motion.rear_recoil_scale = recoil
	motion.recoil_scale = Vector2(recoil, recoil * grip)
	shot_audio.bus = &"SuppressedShots" if model.module_mask & HK416Model.Module.SUPPRESSOR else &"SFX"
	if model.module_mask & FLASHLESS_MUZZLES:
		_flash.clear()
	var mount := get_parent() as PistolAim
	if mount != null:
		mount.refresh_weapon_markers(self)


func get_shot_noise_scale() -> float:
	return SUPPRESSED_NOISE_SCALE if model.module_mask & HK416Model.Module.SUPPRESSOR else 1.0


func get_magnified_sight() -> MagnifiedSight:
	return model.scope if model.module_mask & HK416Model.Module.SCOPE_2X else null


func get_view_muzzle() -> Node3D:
	return _muzzle


func capture_travel_state() -> TravelState:
	var state := super.capture_travel_state()
	state.module_mask = model.module_mask
	return state


func restore_travel_state(state: TravelState) -> void:
	if state.module_mask >= 0:
		set_modules(state.module_mask)
	super.restore_travel_state(state)


func _show_muzzle_flash() -> void:
	if not (model.module_mask & FLASHLESS_MUZZLES):
		_flash.burst(muzzle_flash_intensity)


func _get_bore_start(muzzle: Vector3, direction: Vector3, eye: Vector3) -> Vector3:
	var extension := model.stock_muzzle_position.z - _muzzle.position.z
	return super._get_bore_start(muzzle - direction * extension, direction, eye)
