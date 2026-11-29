extends PistolWeapon

@export var magazine_hand_offset := Vector3(-0.026, -0.012, 0.012)
@export var slide_hand_offset := Vector3(-0.032, 0.097, 0.011)
@export var follow_magazine_rotation := false
@export var mount_grips_to_frame := true

@onready var _frame := pistol.get_node(^"Model/Frame") as Node3D
@onready var _magazine := pistol.get_node(^"Model/Magazine") as Node3D
@onready var _slide := pistol.get_node(^"Model/Slide") as Node3D
@onready var _modular_action := pistol as ModularSidearmAction


func _ready() -> void:
	super._ready()
	if mount_grips_to_frame:
		right_hand_grip.reparent(_frame, false)
		left_hand_grip.reparent(_frame, false)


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
	if not pistol.is_reloading():
		return 0.0
	var time := pistol.anim.current_animation_position
	if pistol.anim.current_animation == &"ReloadEmpty" and time >= 0.98:
		return smoothstep(0.98, 1.08, time) * (1.0 - smoothstep(1.18, 1.38, time))
	return smoothstep(0.0, 0.16, time) * (1.0 - smoothstep(0.80, 0.98, time))


func get_reload_hand_target() -> Transform3D:
	var hand := super.get_reload_hand_target()
	if pistol.anim.current_animation == &"ReloadEmpty" and pistol.anim.current_animation_position >= 0.98:
		hand.origin = _slide.to_global(slide_hand_offset)
	else:
		hand.origin = _magazine.to_global(magazine_hand_offset)
		if follow_magazine_rotation:
			var frame_basis := _frame.global_basis.orthonormalized()
			hand.basis = _magazine.global_basis.orthonormalized() * frame_basis.inverse() * hand.basis
	return hand
