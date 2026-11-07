class_name PistolAim
extends Node3D

const HIP_POSITION := Vector3(0.28, -0.28, -0.62)
const HIP_ROLL := deg_to_rad(7.0)
const ADS_SIGHT_POSITION := Vector3(0.0, 0.0, -0.39)
const ADS_FOV_REDUCTION := 8.0
const ADS_SENSITIVITY := 0.75
const ADS_BLEND_SPEED := 16.0
const WEAPON_SCALE := 1.65

@export var free_aim_limits_degrees := Vector2(12.0, 8.0)

@onready var _camera: Camera3D = get_parent() as Camera3D
@onready var _base_fov: float = _camera.fov

var _free_aim := Vector2.ZERO
var _ads_weight: float = 0.0
var _ads_position := Vector3.ZERO


func mount_weapon(weapon: PistolWeapon) -> void:
	var previous_parent := weapon.get_parent()
	if previous_parent != null:
		previous_parent.remove_child(weapon)
	add_child(weapon)
	weapon.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * WEAPON_SCALE), Vector3.ZERO)
	_ads_position = ADS_SIGHT_POSITION - weapon.iron_sight.position * WEAPON_SCALE
	reset_aim()
	visible = true


func apply_look(look_delta: Vector2, aiming: bool) -> Vector2:
	if aiming:
		return look_delta * ADS_SENSITIVITY
	var limits := free_aim_limits_degrees * (PI / 180.0)
	var next_aim := (_free_aim + look_delta).clamp(-limits, limits)
	# Transfer only the movement past the weapon's limits to the camera.
	var camera_delta := look_delta - (next_aim - _free_aim)
	_free_aim = next_aim
	return camera_delta


func update_pose(delta: float, aiming: bool) -> void:
	var blend := 1.0 - exp(-ADS_BLEND_SPEED * delta)
	_ads_weight = lerpf(_ads_weight, 1.0 if aiming else 0.0, blend)
	if aiming:
		_free_aim = _free_aim.lerp(Vector2.ZERO, blend)
	_apply_pose()


func reset_aim() -> void:
	_free_aim = Vector2.ZERO
	_ads_weight = 0.0
	_apply_pose()


func _apply_pose() -> void:
	var aim_basis := Basis.from_euler(Vector3(_free_aim.y, _free_aim.x, 0.0))
	position = aim_basis * HIP_POSITION.lerp(_ads_position, _ads_weight)
	basis = aim_basis * Basis(Vector3.BACK, lerpf(HIP_ROLL, 0.0, _ads_weight))
	_camera.fov = _base_fov - ADS_FOV_REDUCTION * _ads_weight
