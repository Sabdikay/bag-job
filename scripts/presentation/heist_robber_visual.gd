class_name HeistRobberVisual
extends Node3D
## The two balaclava states in the character kit use separate skinned meshes.

const MASK_TIME := 0.64
const MASK_SWAP_TIME := 0.34
const FIRE_FRAME := 4.0 / 30.0
const GRENADE_PIN_FRAME := 8.0 / 30.0
const GRENADE_RELEASE_FRAME := 40.0 / 30.0

@onready var _mask_up := find_child("CH_BalaclavaUp", true, false) as MeshInstance3D
@onready var _mask_down := find_child("CH_BalaclavaDown", true, false) as MeshInstance3D
var _mask_elapsed := MASK_TIME
var _mask_target := false


func _ready() -> void:
	set_mask(false)


func set_mask(masked: bool, animate: bool = false) -> void:
	animate = animate and _mask_down.visible != masked
	_mask_target = masked
	_mask_elapsed = 0.0 if animate else MASK_TIME
	if not animate:
		_show_mask(masked)


func advance_mask(delta: float) -> void:
	if _mask_elapsed >= MASK_TIME:
		return
	_mask_elapsed = minf(_mask_elapsed + delta, MASK_TIME)
	if _mask_elapsed >= MASK_SWAP_TIME:
		_show_mask(_mask_target)


func mask_hand_weight() -> float:
	return smoothstep(0.02, 0.22, _mask_elapsed) * (1.0 - smoothstep(0.42, MASK_TIME, _mask_elapsed))


func mask_grab_in_head() -> Vector3:
	var pull := smoothstep(0.23, 0.40, _mask_elapsed)
	var height := lerpf(0.188, 0.095, pull) if _mask_target else lerpf(0.095, 0.188, pull)
	return Vector3(0.085, height, 0.15)


func _show_mask(masked: bool) -> void:
	_mask_up.visible = not masked
	_mask_down.visible = masked
