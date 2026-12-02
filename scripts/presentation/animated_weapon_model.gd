class_name AnimatedWeaponModel
extends Node3D

const BOX_STAGES := Vector3(0.30, 0.48, 0.67)
const BOX_PULL_START := 0.10
const BOX_RELOAD_END := 0.77
const BOX_RELOAD_WRIST := Basis(
	Vector3(0.9868067, 0.1360673, 0.0877395),
	Vector3(0.0951608, -0.0490192, -0.9942543),
	Vector3(-0.1309845, 0.9894861, -0.0613208))
@onready var _box_magazine := get_node_or_null(^"Model/MagazinePivot") as Node3D
@onready var _box_rest := _box_magazine.transform if _box_magazine != null else Transform3D.IDENTITY
var view_pose := Transform3D.IDENTITY
var _reload_handoff := preload("res://scripts/presentation/reload_handoff.gd").new()


func get_body_pose() -> Transform3D:
	return Transform3D.IDENTITY.interpolate_with(view_pose, 0.64)


func get_support_pose() -> Transform3D:
	return ($LeftHandGrip as Marker3D).transform


func fit_support_pose(_weapon_pose: Transform3D, _pocket: Vector3) -> Transform3D:
	return get_support_pose()


func fit_box_magazine(weapon_pose: Transform3D, pocket: Vector3, time: float, travel: float,
		hand_offset: Vector3) -> Transform3D:
	var nominal := _box_rest
	var pull := smoothstep(BOX_PULL_START, BOX_STAGES.x, time)
	var seat := smoothstep(BOX_STAGES.y, BOX_STAGES.z, time)
	nominal.origin.y -= travel * (pull - seat)
	var wrist := Transform3D(BOX_RELOAD_WRIST, nominal * hand_offset)
	return _reload_handoff.fit_magazine(_box_magazine, self, weapon_pose, nominal, wrist, pocket, time, BOX_STAGES)


func reset_box_magazine() -> void:
	_reload_handoff.clear()
	_box_magazine.transform = _box_rest
	_box_magazine.show()


static func box_reload_weight(time: float) -> float:
	return smoothstep(0.0, BOX_PULL_START, time) * (1.0 - smoothstep(BOX_STAGES.z, BOX_RELOAD_END, time))
