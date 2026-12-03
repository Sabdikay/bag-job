class_name GlockWeapon
extends PistolWeapon
## Chunky stylized Glock sidearm with underbarrel tactical flashlight and suppressor support.

const ReloadHandoff := preload("res://scripts/presentation/reload_handoff.gd")
const SUPPORTED_MODULES := HK416Model.Module.FLASHLIGHT | HK416Model.Module.SUPPRESSOR
const BURST_KICK_MULTIPLIER := 1.75
const BURST_RECOIL_STEP := Vector2(-0.0035, 0.028)
const BURST_RECOIL_LIMIT := BURST_RECOIL_STEP * CartoonPistol.BURST_ROUNDS
const BURST_RECOIL_HOLD := 0.14
const BURST_RECOIL_RECOVERY := 0.65

@onready var _action := pistol as CartoonPistol
@onready var _burst_shot_audio: AudioStreamPlayer3D = $BurstShotAudio
@onready var _flashlight := _grips.get_node_or_null(^"InspectionMounts/Side/UnderbarrelFlashlight") as Node3D
@onready var _suppressor := _grips.get_node_or_null(^"InspectionMounts/Muzzle/Suppressor") as Node3D
@onready var _suppressed_tip := _suppressor.get_node_or_null(^"Tip") as Marker3D if _suppressor != null else null
@onready var _flash_nodes: Array[Node] = pistol.find_children("MuzzleFlashFX*", "Node3D", true, false)

var _module_mask: int = 0
var _suppressed_extension: float = 0.15
var _handoff := ReloadHandoff.new()
var _reload_wrist := Transform3D.IDENTITY
var _pistol_rig: Skeleton3D
var _magazine_bone: int = -1
var _magazine_node: Node3D
var _magazine_rest := Transform3D.IDENTITY
var _burst_recoil_hold := 0.0


func _ready() -> void:
	super._ready()
	if _suppressed_tip != null and pistol != null and pistol.muzzle != null:
		_suppressed_extension = maxf(0.0, to_local(pistol.muzzle.global_position).distance_to(to_local(_suppressed_tip.global_position)))
	if pistol != null:
		_pistol_rig = pistol.find_child("Skeleton3D", true, false) as Skeleton3D
		if _pistol_rig != null:
			_magazine_bone = _pistol_rig.find_bone(&"Magazine")
		_magazine_node = pistol.find_child("PistolMagazine", true, false) as Node3D
		if _magazine_node != null:
			_magazine_rest = _magazine_node.transform
	_apply_modules(0)


func deactivate() -> void:
	super.deactivate()
	_burst_shot_audio.stop()
	_burst_recoil_hold = 0.0
	_handoff.clear()
	if is_instance_valid(_magazine_node):
		_magazine_node.transform = _magazine_rest
		_magazine_node.visible = true


func capture_travel_state() -> TravelState:
	var state := super.capture_travel_state()
	state.alternate_fire = _action.burst_enabled
	return state


func restore_travel_state(state: TravelState) -> void:
	_action.burst_enabled = state.alternate_fire
	super.restore_travel_state(state)


func pull_trigger() -> void:
	if is_active():
		_action.pull_trigger()


func release_trigger() -> void:
	_action.release_trigger()


func cancel_trigger() -> void:
	_action.cancel_burst()


func toggle_fire_mode() -> String:
	_action.burst_enabled = not _action.burst_enabled
	_play_cocking()
	return "BURST" if _action.burst_enabled else "SEMI"


func _process(delta: float) -> void:
	super._process(delta)
	_burst_recoil_hold = maxf(0.0, _burst_recoil_hold - delta)
	if _burst_recoil_hold == 0.0:
		motion.aim_recoil = motion.aim_recoil.move_toward(Vector2.ZERO, BURST_RECOIL_RECOVERY * delta)


func _present_shot() -> void:
	if _action.anim.current_animation != &"ShootRapid":
		super._present_shot()
		return
	_burst_shot_audio.play()
	motion.add_recoil(BURST_KICK_MULTIPLIER)
	# Preserve some of the kick between rounds of the same burst.
	motion.aim_recoil = (motion.aim_recoil + BURST_RECOIL_STEP).clamp(
		Vector2(BURST_RECOIL_LIMIT.x, 0.0), Vector2(0.0, BURST_RECOIL_LIMIT.y))
	_burst_recoil_hold = BURST_RECOIL_HOLD


func get_available_modules() -> int:
	return SUPPORTED_MODULES


func get_module_mask() -> int:
	return _module_mask


func set_modules(mask: int) -> void:
	_apply_modules(mask & SUPPORTED_MODULES)


func _apply_modules(mask: int) -> void:
	_module_mask = mask
	var use_flashlight := (_module_mask & HK416Model.Module.FLASHLIGHT) != 0
	var use_suppressor := (_module_mask & HK416Model.Module.SUPPRESSOR) != 0
	if _flashlight != null:
		_flashlight.visible = use_flashlight
	if _suppressor != null:
		_suppressor.visible = use_suppressor
	for node: Node in _flash_nodes:
		var mesh := node as GeometryInstance3D
		if mesh != null:
			mesh.visible = not use_suppressor
	if shot_audio != null:
		shot_audio.bus = &"SuppressedShots" if use_suppressor else &"SFX"
	_burst_shot_audio.bus = shot_audio.bus


func get_view_muzzle() -> Node3D:
	if (_module_mask & HK416Model.Module.SUPPRESSOR) != 0 and _suppressed_tip != null:
		return _suppressed_tip
	return super.get_view_muzzle()


func get_shot_noise_scale() -> float:
	if (_module_mask & HK416Model.Module.SUPPRESSOR) != 0:
		return SUPPRESSED_NOISE_SCALE
	return super.get_shot_noise_scale()


func _get_bore_start(muzzle: Vector3, direction: Vector3, eye: Vector3) -> Vector3:
	if (_module_mask & HK416Model.Module.SUPPRESSOR) != 0:
		muzzle -= direction * _suppressed_extension
	return super._get_bore_start(muzzle, direction, eye)


func get_reload_hand_weight() -> float:
	var time := get_magazine_reload_time()
	return 0.0 if time < 0.0 else smoothstep(0.0, 0.10, time) * (1.0 - smoothstep(0.80, 1.15, time))


func get_reload_hand_target() -> Transform3D:
	return _reload_wrist


func sync_hand_grips(pocket: Vector3 = Vector3.INF) -> void:
	if not is_instance_valid(_magazine_node) or not is_instance_valid(_pistol_rig) or _magazine_bone < 0:
		_reload_wrist = left_hand_grip.global_transform.orthonormalized()
		return
	var time := get_magazine_reload_time()
	if time < 0.0 and _handoff._last_time < 0.0:
		_reload_wrist = left_hand_grip.global_transform.orthonormalized()
		return
	if time < 0.0:
		_handoff.clear()
		_magazine_node.transform = _magazine_rest
		_magazine_node.visible = true
		_reload_wrist = left_hand_grip.global_transform.orthonormalized()
		return
	var attachment := _magazine_node.get_parent() as BoneAttachment3D
	if attachment != null:
		attachment.on_skeleton_update()
	var mag_pose := _pistol_rig.get_bone_global_pose(_magazine_bone)
	var local := _grips.global_transform.affine_inverse() * _pistol_rig.global_transform * mag_pose
	var wrist_basis := Basis(Vector3.RIGHT, MAGAZINE_GRIP_PITCH) * left_hand_grip.basis
	var wrist_local := Transform3D(wrist_basis, local.origin + Vector3(-0.036, -0.037, 0.015))
	var shift := Vector3.ZERO
	if pocket.is_finite():
		var reach := ReloadHandoff.reach(time, ReloadHandoff.PISTOL)
		shift = (_grips.global_transform.affine_inverse() * pocket - wrist_local.origin) * reach
	_handoff.present(_magazine_node, pistol, _magazine_rest, shift, time, ReloadHandoff.PISTOL)
	wrist_local.origin += shift
	_reload_wrist = (_grips.global_transform * wrist_local).orthonormalized()
