class_name AA12Model
extends AnimatedWeaponModel

enum Action { READY, DRAW, RELOAD, RECOVER, STOW, STOWED }

const GRAPHITE_FINISH := 1 << 16
const DRUM_RELEASE := 0.21
const DRUM_SEATED := 0.81
const DRUM_SWAP := 0.50
const DRUM_OUT_OF_VIEW := 0.44
const DRUM_BACK_IN_VIEW := 0.55
const SHOT_CYCLE := 0.10

@onready var magazine: Node3D = $Model/MagazinePivot
@onready var finish_point: Marker3D = $FinishPoint
@onready var _cover: Node3D = $Model/PortCoverPivot
@onready var _receiver: MeshInstance3D = $Model/Receiver
@onready var _support: Marker3D = $LeftHandGrip
@onready var _drum_grip: Marker3D = $DrumGrip
@onready var _handoff: Marker3D = $SupportHandoff
@onready var _magazine_rest := magazine.transform
@onready var _cover_rest := _cover.position

var _drum_exchange := -1.0
var _drum_nominal := Transform3D.IDENTITY
var load_pose := Transform3D.IDENTITY
var load_weight := 0.0
var module_mask := 0
var _shot_elapsed := SHOT_CYCLE
var _last_shot := -1
var _graphite_receiver: MeshInstance3D


func _ready() -> void:
	# Both finishes share the receiver mesh. Mounting binds depth and layer
	# settings to both, so switching finishes preserves view-model clipping.
	_graphite_receiver = MeshInstance3D.new()
	_graphite_receiver.name = &"GraphiteReceiver"
	_graphite_receiver.mesh = _receiver.mesh
	_graphite_receiver.transform = _receiver.transform
	for index in _receiver.mesh.get_surface_count():
		var original := _receiver.mesh.surface_get_material(index) as BaseMaterial3D
		var graphite := original.duplicate() as BaseMaterial3D
		graphite.albedo_color = graphite.albedo_color.lerp(Color(0.39, 0.43, 0.45), 0.40)
		_graphite_receiver.set_surface_override_material(index, graphite)
	$Model.add_child(_graphite_receiver)
	_graphite_receiver.hide()
	set_process(false)


func set_modules(mask: int) -> void:
	module_mask = mask & GRAPHITE_FINISH
	_receiver.visible = module_mask == 0
	_graphite_receiver.visible = module_mask != 0


func sample(action: Action, progress: float, interrupted_at: float = 0.0) -> void:
	var reload_progress := 0.0
	if action == Action.RELOAD:
		reload_progress = progress
	elif action == Action.RECOVER:
		var destination := 0.0 if interrupted_at < DRUM_SWAP else 1.0
		reload_progress = lerpf(interrupted_at, destination, smoothstep(0.0, 1.0, progress))
	_drum_exchange = reload_progress if action == Action.RELOAD else -1.0
	_update_drum(reload_progress)
	_drum_nominal = magazine.transform
	if _drum_exchange < 0.0:
		_reload_handoff.clear()

	var lowered := 0.0
	match action:
		Action.DRAW:
			lowered = 1.0 - smoothstep(0.0, 0.87, progress)
			lowered -= 0.055 * sin(PI * smoothstep(0.69, 1.0, progress))
		Action.STOW:
			lowered = smoothstep(0.0, 1.0, progress)
		Action.STOWED:
			lowered = 1.0
	var tilt := smoothstep(0.0, DRUM_RELEASE, reload_progress) * (1.0 - smoothstep(DRUM_SEATED, 1.0, reload_progress))
	var angles := Vector3(-0.39, -0.17, 0.32) * lowered + Vector3(0.16, -0.09, -0.38) * tilt
	var offset := Vector3(0.096, -0.245, 0.035) * lowered + Vector3(0.046, 0.073, 0.036) * tilt
	view_pose = Transform3D(Basis.from_euler(angles), offset)


func get_support_pose() -> Transform3D:
	return _support.transform.interpolate_with(load_pose, load_weight)


func fit_reload_pose(weapon_pose: Transform3D, pocket: Vector3) -> Transform3D:
	if _drum_exchange < 0.0:
		return load_pose
	return _reload_handoff.fit_magazine(magazine, self, weapon_pose, _drum_nominal,
		load_pose, pocket, _drum_exchange, Vector3(DRUM_OUT_OF_VIEW, DRUM_BACK_IN_VIEW, DRUM_SEATED))


func fit_support_pose(weapon_pose: Transform3D, pocket: Vector3) -> Transform3D:
	return _support.transform.interpolate_with(fit_reload_pose(weapon_pose, pocket), load_weight)


func play_shot() -> void:
	_shot_elapsed = 0.0
	set_process(true)


func sync_shot(serial: int) -> bool:
	var fired := _last_shot >= 0 and serial != _last_shot
	_last_shot = serial
	if fired:
		play_shot()
	return fired


func clear_shot() -> void:
	_shot_elapsed = SHOT_CYCLE
	_cover.position = _cover_rest
	set_process(false)


func _process(delta: float) -> void:
	_shot_elapsed = minf(_shot_elapsed + delta, SHOT_CYCLE)
	var phase := _shot_elapsed / SHOT_CYCLE
	_cover.position = _cover_rest + Vector3.BACK * 0.045 * (
		smoothstep(0.0, 0.18, phase) * (1.0 - smoothstep(0.26, 1.0, phase)))
	if _shot_elapsed >= SHOT_CYCLE:
		set_process(false)


func _update_drum(progress: float) -> void:
	magazine.transform = _drum_transform(progress)
	magazine.visible = progress < DRUM_OUT_OF_VIEW or progress >= DRUM_BACK_IN_VIEW
	var drum_pose := magazine.transform * _magazine_rest.affine_inverse() * _drum_grip.transform
	# Keep the wrist continuous while the outgoing and incoming drums are off frame.
	if not magazine.visible:
		var outgoing := _drum_transform(DRUM_OUT_OF_VIEW) * _magazine_rest.affine_inverse() * _drum_grip.transform
		var incoming := _drum_transform(DRUM_BACK_IN_VIEW) * _magazine_rest.affine_inverse() * _drum_grip.transform
		drum_pose = outgoing.interpolate_with(incoming, smoothstep(DRUM_OUT_OF_VIEW, DRUM_BACK_IN_VIEW, progress))
	var grip := smoothstep(0.08, DRUM_RELEASE, progress) * (1.0 - smoothstep(DRUM_SEATED, 0.94, progress))
	load_pose = _support.transform.interpolate_with(_handoff.transform,
		smoothstep(0.0, 0.10, progress) * (1.0 - smoothstep(0.94, 1.0, progress)))
	load_pose = load_pose.interpolate_with(drum_pose, grip)
	load_weight = smoothstep(0.0, 0.06, progress) * (1.0 - smoothstep(0.95, 1.0, progress))


func _drum_transform(progress: float) -> Transform3D:
	var offset := Vector3.ZERO
	var roll := 0.0
	if progress < DRUM_SWAP:
		var lower := smoothstep(DRUM_RELEASE, 0.34, progress)
		var swing := smoothstep(0.30, 0.46, progress)
		offset = Vector3(-0.095, -0.105, -0.014) * swing + Vector3.DOWN * 0.079 * lower
		roll = -0.35 * swing
	else:
		var raise := 1.0 - smoothstep(DRUM_BACK_IN_VIEW, 0.72, progress)
		var seat := 1.0 - smoothstep(0.69, DRUM_SEATED, progress)
		offset = Vector3(-0.078, -0.089, -0.031) * raise + Vector3.DOWN * 0.080 * seat
		roll = -0.28 * raise
	return Transform3D(Basis(Vector3.BACK, roll), _magazine_rest.origin + offset)
