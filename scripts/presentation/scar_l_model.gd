class_name SCARLModel
extends HK416Model

const RELOAD_TRAVEL := 0.14
const RELOAD_HAND_OFFSET := Vector3(-0.044, -0.054, 0.015)
const MAG_REMOVED := 0.30
const MAG_RETURN := 0.48
const MAG_SEATED := 0.67
# Wrap the trigger-hand thumb behind the grip, below the receiver bevel.
const THUMB_WRAP := Quaternion(-0.163450, 0.000002, -0.040205, 0.985732)

@onready var magazine: Node3D = $Model/MagazinePivot
@onready var bolt: Node3D = $Model/BoltGroup
@onready var _magazine_home := magazine.position
@onready var _bolt_home := bolt.position

var _bolt_cycle: Tween
var _shot_serial := -1
var _reload_time := -1.0
var _nominal_magazine := Transform3D.IDENTITY


func sample_pose(handling: float, reload_time: float) -> void:
	_reload_time = reload_time
	var draw_arc := Basis.from_euler(Vector3(-0.56, 0.18, 0.14) * handling)
	var tilt := reload_hand_weight(reload_time)
	var reload_roll := Basis.from_euler(Vector3(0.055, 0.08, -0.17) * tilt)
	view_pose = Transform3D(draw_arc * reload_roll,
		Vector3(0.052, -0.30, 0.080) * handling + Vector3(-0.025, 0.0, 0.0) * tilt)
	var extract := smoothstep(0.10, MAG_REMOVED, reload_time)
	var insert := smoothstep(MAG_RETURN, MAG_SEATED, reload_time)
	magazine.position = _magazine_home + Vector3.DOWN * RELOAD_TRAVEL * (extract - insert)
	# The old magazine leaves the view and the replacement enters from the support side.
	var incoming := 1.0 - insert if reload_time >= MAG_RETURN else 0.0
	magazine.position += Vector3(-0.028, 0.0, 0.012) * incoming
	magazine.rotation.z = -0.09 * incoming
	magazine.visible = reload_time < MAG_REMOVED or reload_time >= MAG_RETURN

	_nominal_magazine = magazine.transform
	if reload_time < 0.0:
		_reload_handoff.clear()


static func reload_hand_weight(time: float) -> float:
	return smoothstep(0.0, 0.10, time) * (1.0 - smoothstep(MAG_SEATED, AR15Weapon.RELOAD_DURATION, time))


func get_reload_pose() -> Transform3D:
	return Transform3D(AR15Weapon.RELOAD_GRIP_BASIS, magazine.transform * RELOAD_HAND_OFFSET)


func fit_reload_pose(weapon_pose: Transform3D, pocket: Vector3) -> Transform3D:
	magazine.transform = _nominal_magazine
	return _reload_handoff.fit_magazine(magazine, self, weapon_pose, _nominal_magazine,
		get_reload_pose(), pocket, _reload_time, Vector3(MAG_REMOVED, MAG_RETURN, MAG_SEATED))


func fit_support_pose(weapon_pose: Transform3D, pocket: Vector3) -> Transform3D:
	var reload_pose := fit_reload_pose(weapon_pose, pocket)
	return super.get_support_pose().interpolate_with(reload_pose, reload_hand_weight(_reload_time))


func get_support_pose() -> Transform3D:
	return super.get_support_pose().interpolate_with(get_reload_pose(), reload_hand_weight(_reload_time))


func play_shot() -> void:
	reset_bolt()
	bolt.position.z += 0.025
	_bolt_cycle = create_tween()
	_bolt_cycle.tween_property(bolt, ^"position", _bolt_home, 0.055).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func sample_shot(serial: int, already_visible: bool = true) -> bool:
	var fired := already_visible and _shot_serial >= 0 and _shot_serial != serial
	_shot_serial = serial
	if fired:
		play_shot()
	return fired


func reset_bolt() -> void:
	if _bolt_cycle != null:
		_bolt_cycle.kill()
		_bolt_cycle = null
	bolt.position = _bolt_home
