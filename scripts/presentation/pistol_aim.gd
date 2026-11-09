class_name PistolAim
extends Node3D

const HIP_POSITION := Vector3(0.28, -0.28, -0.62)
const HIP_ROLL := deg_to_rad(7.0)
const RIFLE_HIP_POSITION := Vector3(0.23, -0.265, -0.36)
const RIFLE_HIP_ROLL := deg_to_rad(4.0)
const ADS_SIGHT_POSITION := Vector3(0.0, 0.0, -0.39)
const RIFLE_ADS_SIGHT_POSITION := Vector3(0.0, 0.0, -0.32)
const ADS_FOV_REDUCTION := 8.0
const ADS_SENSITIVITY := 0.75
const ADS_BLEND_SPEED := 16.0

@export var free_aim_limits_degrees := Vector2(12.0, 8.0)

@onready var _camera: Camera3D = get_parent() as Camera3D
@onready var _base_fov: float = _camera.fov

var _free_aim := Vector2.ZERO
var _ads_weight: float = 0.0
var _ads_position := Vector3.ZERO
var _hip_position := HIP_POSITION
var _hip_roll := HIP_ROLL
var _world_shadow_modes: Dictionary[GeometryInstance3D, int] = {}


func mount_weapon(weapon: PistolWeapon) -> void:
	var previous_parent := weapon.get_parent()
	if previous_parent != null:
		previous_parent.remove_child(weapon)
	add_child(weapon)
	weapon.transform = Transform3D.IDENTITY
	for part: GeometryInstance3D in weapon.find_children("*", "GeometryInstance3D", true, false):
		_world_shadow_modes[part] = part.cast_shadow
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rifle := weapon.kind == PistolWeapon.Kind.AR15
	var sight_position := RIFLE_ADS_SIGHT_POSITION if rifle else ADS_SIGHT_POSITION
	_ads_position = sight_position - weapon.to_local(weapon.iron_sight.global_position)
	_hip_position = RIFLE_HIP_POSITION if rifle else HIP_POSITION
	_hip_roll = RIFLE_HIP_ROLL if rifle else HIP_ROLL
	reset_aim()
	visible = true


func restore_weapon_shadows() -> void:
	for part: GeometryInstance3D in _world_shadow_modes:
		if is_instance_valid(part):
			part.cast_shadow = _world_shadow_modes[part] as GeometryInstance3D.ShadowCastingSetting
	_world_shadow_modes.clear()


func apply_look(look_delta: Vector2, aiming: bool) -> Vector2:
	if aiming:
		return look_delta * ADS_SENSITIVITY
	var next_aim := clamp_aim_offset(_free_aim + look_delta)
	# Transfer only the movement past the weapon's limits to the camera.
	var camera_delta := look_delta - (next_aim - _free_aim)
	_free_aim = next_aim
	return camera_delta


func get_aim_offset() -> Vector2:
	return _free_aim


func clamp_aim_offset(offset: Vector2) -> Vector2:
	var limits := free_aim_limits_degrees * (PI / 180.0)
	return offset.clamp(-limits, limits) if offset.is_finite() else Vector2.ZERO


func get_aim_direction(offset: Vector2) -> Vector3:
	return _camera.global_basis * -_aim_basis(offset).z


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
	var aim_basis := _aim_basis(_free_aim)
	position = aim_basis * _hip_position.lerp(_ads_position, _ads_weight)
	basis = aim_basis * Basis(Vector3.BACK, lerpf(_hip_roll, 0.0, _ads_weight))
	_camera.fov = _base_fov - ADS_FOV_REDUCTION * _ads_weight


func _aim_basis(offset: Vector2) -> Basis:
	return Basis.from_euler(Vector3(offset.y, offset.x, 0.0))
