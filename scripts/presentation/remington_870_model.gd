class_name Remington870Model
extends AnimatedWeaponModel

enum Action { READY, DRAW, PUMP, LOAD, RECOVER, STOW, STOWED }

const MOE_FORE_END := 1 << 14
const SHELL_CARRIER := 1 << 15
const MODULES := MOE_FORE_END | SHELL_CARRIER | HK416Model.Module.REFLEX
const MOE_SUPPORT_OFFSET := Vector3(-0.002, -0.005, 0.0)
const PUMP_BACK := 0.19
const SHELL_EJECT := 0.43
const PUMP_FORWARD := 0.54
const SHELL_SEATED := 0.69
const PUMP_TRAVEL := 0.07728
const COVER_TRAVEL := 0.05244

const SHELL_FROM := Vector3(-0.081, -0.148, -0.072)
const SHELL_APPROACH := Vector3(-0.003, -0.059, -0.105)
const HAND_OFFSET := Vector3(-0.030, -0.018, 0.044)
@onready var pump: Node3D = $Geometry/Pump
@onready var _standard_fore_end: Node3D = $"Geometry/Pump/Ribbed fore-end"
@onready var _moe_fore_end: Node3D = $Geometry/Pump/MOEForeEnd
@onready var shell_carrier: Node3D = $ShellCarrier
@onready var optic_mount: Node3D = $OpticMount
@onready var reflex_sight: ReflexSight = $OpticMount/ReflexSight
@onready var reflex_aim: Marker3D = $OpticMount/ReflexAim
@onready var _port_cover: Node3D = $Geometry/PortCover
@onready var support_grip: Marker3D = $LeftHandGrip
@onready var loading_port: Marker3D = $LoadingPort
@onready var loading_shell: Node3D = $LoadingShell
@onready var _support_rest := support_grip.position
@onready var _pump_rest := pump.position
@onready var _cover_rest := _port_cover.position

var load_pose := Transform3D.IDENTITY
var load_weight := 0.0
var module_mask := 0
var _load_hand_basis := Basis.from_euler(Vector3(-0.17, -0.20, -0.94))


func set_modules(mask: int) -> void:
	var next := mask & MODULES
	if module_mask == next:
		return
	module_mask = next
	var use_moe := bool(module_mask & MOE_FORE_END)
	_moe_fore_end.visible = use_moe
	_standard_fore_end.visible = not use_moe
	shell_carrier.visible = bool(module_mask & SHELL_CARRIER)
	optic_mount.visible = bool(module_mask & HK416Model.Module.REFLEX)
	_update_support_grip()


func sample(action: Action, progress: float, interrupted_at: float = 0.0) -> void:
	var travel := 0.0
	if action == Action.PUMP:
		travel = smoothstep(PUMP_BACK, SHELL_EJECT, progress) * (1.0 - smoothstep(PUMP_FORWARD, 0.89, progress))
	pump.position = _pump_rest + Vector3.BACK * (PUMP_TRAVEL * travel)
	_update_support_grip()
	_port_cover.position = _cover_rest + Vector3.BACK * (COVER_TRAVEL * travel)

	var load_progress := 0.0
	load_weight = 0.0
	if action == Action.LOAD:
		load_progress = progress
		load_weight = _hand_weight(progress)
	elif action == Action.RECOVER:
		var return_weight := smoothstep(0.0, 1.0, progress)
		var end := 0.21 if interrupted_at < SHELL_SEATED else 1.0
		load_progress = lerpf(interrupted_at, end, return_weight)
		load_weight = _hand_weight(interrupted_at) * (1.0 - return_weight)
	_update_shell(load_progress)

	var lowered := 0.0
	match action:
		Action.DRAW: lowered = 1.0 - smoothstep(0.0, 1.0, progress)
		Action.STOW: lowered = smoothstep(0.0, 1.0, progress)
		Action.STOWED: lowered = 1.0
	var angles := Vector3(-0.45, 0.16, 0.18) * lowered + Vector3(-0.045, 0.0, 0.048) * travel
	angles += Vector3(-0.075, 0.0, 0.24) * load_weight
	var offset := Vector3(0.055, -0.28, 0.025) * lowered + Vector3(0.0, -0.016, 0.014) * travel
	offset += Vector3(0.0, 0.050, 0.012) * load_weight
	view_pose = Transform3D(Basis.from_euler(angles), offset)


func get_support_pose() -> Transform3D:
	return support_grip.transform.interpolate_with(load_pose, load_weight)


func _update_support_grip() -> void:
	var grip_offset := MOE_SUPPORT_OFFSET if module_mask & MOE_FORE_END else Vector3.ZERO
	support_grip.position = _support_rest + pump.position - _pump_rest + grip_offset


func _update_shell(progress: float) -> void:
	var raise := smoothstep(0.23, 0.46, progress)
	var insert := smoothstep(0.46, SHELL_SEATED, progress)
	var shell_point := SHELL_FROM.lerp(SHELL_APPROACH, raise).lerp(loading_port.position, insert)
	var pitch := lerpf(-0.63, -PI * 0.5, raise)
	loading_shell.transform = Transform3D(Basis(Vector3.RIGHT, pitch), shell_point)
	loading_shell.visible = progress >= 0.23 and progress < SHELL_SEATED
	load_pose = Transform3D(_load_hand_basis, shell_point + HAND_OFFSET)


static func _hand_weight(progress: float) -> float:
	return smoothstep(0.0, 0.22, progress) * (1.0 - smoothstep(SHELL_SEATED, 1.0, progress))
