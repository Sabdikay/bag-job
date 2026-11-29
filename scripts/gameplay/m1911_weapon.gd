class_name M1911Weapon
extends "res://scripts/gameplay/sidearm_weapon.gd"

@onready var flash: AR15MuzzleFlash = $Recoil/M1911/Muzzle/Flash/Burst


func _ready() -> void:
	right_hand_grip.transform = M1911Grip.RIGHT_HAND
	left_hand_grip.transform = M1911Grip.LEFT_HAND
	super._ready()


func get_reload_hand_weight() -> float:
	if not pistol.is_reloading():
		return 0.0
	var time := pistol.anim.current_animation_position
	return smoothstep(0.0, 0.12, time) * (1.0 - smoothstep(0.86, 1.15, time))


func get_reload_hand_target() -> Transform3D:
	var hand := left_hand_grip.global_transform.orthonormalized()
	var offset := Vector3(-0.017, -0.008, 0.004)
	if _modular_action.has_extended_magazine():
		offset += Vector3(0, -0.026, 0.005)
	hand.origin = _magazine.to_global(offset)
	return hand
