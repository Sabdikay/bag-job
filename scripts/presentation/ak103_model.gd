class_name AK103Model
extends HK416Model

const Grip := preload("res://assets/weapons/ak103/body_grip.gd")
const HAND_ON_MAGAZINE := 0.15
const MAG_OUT := 0.37
const MAG_RETURN := 0.55
const MAG_SEATED := 0.78
const RELOAD_END := 0.98
const MAG_HAND_OFFSET := Vector3(-0.044, -0.062, -0.029)

@onready var magazine: Node3D = $Model/MagazinePivot
@onready var bolt: Node3D = $Model/BoltGroup
@onready var body_mount_transform := ($RightHandGrip as Marker3D).transform.orthonormalized().inverse()
@onready var _magazine_home := magazine.transform
@onready var _bolt_home := bolt.position

var _reload_time := -1.0
var _nominal_magazine := Transform3D.IDENTITY
var _bolt_cycle: Tween
var _shot_serial := -1


func _ready() -> void:
	super._ready()
	$RightHandGrip.transform = Grip.RIGHT_WRIST
	$LeftHandGrip.transform = Grip.LEFT_WRIST
	body_mount_transform = Grip.RIGHT_WRIST.orthonormalized().affine_inverse()


func set_modules(mask: int) -> void:
	var previous := module_mask
	super.set_modules(mask)
	if previous == module_mask:
		return
	$Model/OpticRail.visible = bool(module_mask & OPTICS)


func sample_pose(handling: float, reload_time: float) -> void:
	_reload_time = reload_time
	var draw_arc := Basis.from_euler(Vector3(-0.63, 0.16, 0.18) * handling)
	var tilt := reload_hand_weight(reload_time)
	var reload_arc := Basis.from_euler(Vector3(0.075, 0.045, -0.21) * tilt)
	view_pose = Transform3D(draw_arc * reload_arc,
		Vector3(0.063, -0.32, 0.08) * handling + Vector3(-0.022, -0.016, 0.0) * tilt)

	var extraction := smoothstep(HAND_ON_MAGAZINE, MAG_OUT, reload_time)
	var insertion := smoothstep(MAG_RETURN, MAG_SEATED, reload_time)
	var replacement := extraction - insertion
	var lateral := -0.040 * smoothstep(MAG_OUT - 0.10, MAG_RETURN, reload_time) * (1.0 - insertion)
	var rock := sin(extraction * PI * 0.5) * (1.0 - insertion)
	magazine.transform = Transform3D(
		Basis.from_euler(Vector3(-0.28 * rock, 0.0, -1.65 * lateral)) * _magazine_home.basis,
		_magazine_home.origin + Vector3(lateral, -0.114 * replacement, 0.020 * replacement))
	magazine.visible = reload_time < MAG_OUT or reload_time >= MAG_RETURN

	_nominal_magazine = magazine.transform
	if reload_time < 0.0:
		_reload_handoff.clear()


static func reload_hand_weight(time: float) -> float:
	return smoothstep(0.0, HAND_ON_MAGAZINE, time) * (1.0 - smoothstep(MAG_SEATED, RELOAD_END, time))


func get_reload_pose() -> Transform3D:
	return Transform3D(magazine.basis * AR15Weapon.RELOAD_GRIP_BASIS, magazine.transform * MAG_HAND_OFFSET)


func fit_reload_pose(weapon_pose: Transform3D, pocket: Vector3) -> Transform3D:
	magazine.transform = _nominal_magazine
	return _reload_handoff.fit_magazine(magazine, self, weapon_pose, _nominal_magazine,
		get_reload_pose(), pocket, _reload_time, Vector3(MAG_OUT, MAG_RETURN, MAG_SEATED))


func fit_support_pose(weapon_pose: Transform3D, pocket: Vector3) -> Transform3D:
	var reload_pose := fit_reload_pose(weapon_pose, pocket)
	return super.get_support_pose().interpolate_with(reload_pose, reload_hand_weight(_reload_time))


func get_support_pose() -> Transform3D:
	return super.get_support_pose().interpolate_with(get_reload_pose(), reload_hand_weight(_reload_time))


func play_shot() -> void:
	reset_bolt()
	bolt.position.z += 0.026
	_bolt_cycle = create_tween()
	_bolt_cycle.tween_property(bolt, ^"position", _bolt_home, 0.062).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
