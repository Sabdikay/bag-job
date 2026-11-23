class_name SmokingVisual
extends Node3D
## Cosmetic hand/mouth props; no gameplay or weapon ownership.

const JOINT = preload("res://scenes/objects/smoking_joint.tscn")
const CIGAR = preload("res://scenes/objects/smoking_cigar.tscn")
const OFF := 0
const MOUTH := 1
const HAND := 2
const PINNED := 3

var _mouth: SmokingProp
var _hand: SmokingProp
var _view: SmokingProp
var _head_attachment: BoneAttachment3D
var _hand_attachment: BoneAttachment3D
var _camera: Camera3D
var _kind: int = 0
var _state: int = OFF
var _skeleton: Skeleton3D
var _hand_target: Node3D
var _hand_ik: SkeletonIK3D
var _grip: SkeletonModifier3D
var _hand_weight: float = 0.0
var _motion: Tween
var _mouth_weight: float = 0.0
var puffs_consumed: int = 0
var exhale_count: int = 0
var _puff_serial: int = 0
var _exhale_serial: int = 0
var _predicted_exhale: bool = false
var _exhale_delay: float = -1.0
var _world_exhale: CPUParticles3D
var _view_exhale: CPUParticles3D
const VIEW_MOUTH := Vector3(0.025, -0.065, -0.07)
const VIEW_HAND := Vector3(0.24, -0.26, -0.43)


func setup(skeleton: Skeleton3D, camera: Camera3D) -> void:
	_camera = camera
	_skeleton = skeleton
	_head_attachment = BoneAttachment3D.new()
	_head_attachment.bone_name = &"Head"
	_head_attachment.name = "SmokeMouth"
	skeleton.add_child(_head_attachment)
	_hand_attachment = BoneAttachment3D.new()
	_hand_attachment.bone_name = &"LeftHand"
	_hand_attachment.name = "SmokeHand"
	skeleton.add_child(_hand_attachment)
	_hand_target = Node3D.new()
	add_child(_hand_target)
	_hand_ik = SkeletonIK3D.new()
	_hand_ik.root_bone = &"LeftUpperArm"
	_hand_ik.tip_bone = &"LeftHand"
	_hand_ik.override_tip_basis = true
	skeleton.add_child(_hand_ik)
	_hand_ik.target_node = _hand_ik.get_path_to(_hand_target)
	_hand_ik.interpolation = 0.0
	_hand_ik.start()
	_grip = preload("res://scripts/presentation/smoking_grip.gd").new()
	_grip.hand_side = "Left"
	skeleton.add_child(_grip)
	_world_exhale = preload("res://scripts/presentation/smoking_plume.gd").new() as CPUParticles3D
	_world_exhale.emitting = false
	_head_attachment.add_child(_world_exhale)
	_world_exhale.position = Vector3(0.025, 0.07, 0.16)
	_world_exhale.rotation.y = PI # Character models face +Z.
	_view_exhale = preload("res://scripts/presentation/smoking_plume.gd").new() as CPUParticles3D
	_view_exhale.emitting = false
	_camera.add_child(_view_exhale)
	_view_exhale.layers = PlayerViewLayers.FIRST_PERSON
	_view_exhale.position = Vector3(0, -0.055, -0.12)


func bind_skeleton(skeleton: Skeleton3D) -> void:
	_hand_ik.stop()
	for attachment: Node3D in [_head_attachment, _hand_attachment, _hand_ik, _grip]:
		attachment.reparent(skeleton, false)
	_skeleton = skeleton
	_hand_ik.target_node = _hand_ik.get_path_to(_hand_target)
	_hand_ik.start()


func show_state(kind: int, state: int, puffs: int = -1, puff_serial: int = -1, exhale_serial: int = -1) -> void:
	if kind != _kind:
		_clear_props()
		_kind = kind
		if kind == 3 or kind == 4:
			var packed: PackedScene = JOINT if kind == 3 else CIGAR
			_mouth = packed.instantiate() as SmokingProp
			_hand = packed.instantiate() as SmokingProp
			_view = packed.instantiate() as SmokingProp
			_head_attachment.add_child(_mouth)
			_hand_attachment.add_child(_hand)
			_camera.add_child(_view)
			for part: GeometryInstance3D in _view.find_children("*", "GeometryInstance3D", true, false):
				part.layers = PlayerViewLayers.FIRST_PERSON
			_mouth.position = Vector3(0.025, 0.06, 0.14)
			_mouth.rotation_degrees.x = 100.0
			_hand.position = Vector3(0.0, 0.05, 0.0)
			_hand.rotation_degrees = Vector3(0.0, 0.0, 70.0)
			_world_exhale.configure(0 if kind == 3 else 1, SmokingProp._smoke_texture(), true)
			_view_exhale.configure(0 if kind == 3 else 1, SmokingProp._smoke_texture(), true)
			puffs_consumed = 0
			_puff_serial = 0
			_exhale_serial = 0
			_predicted_exhale = false
	_skeleton.move_child(_hand_ik, -1)
	_skeleton.move_child(_grip, -1)
	var previous_state := _state
	_state = state
	if _mouth == null:
		return
	if previous_state == OFF and state != OFF:
		for prop: SmokingProp in [_mouth, _hand, _view]:
			prop.set_burn_progress(0, true)
	if puffs >= 0:
		puffs_consumed = puffs
		var limit := 7.0 if kind == 3 else 10.0
		for prop: SmokingProp in [_mouth, _hand, _view]:
			prop.set_burn_progress(puffs / limit)
			if puff_serial > _puff_serial:
				prop.pulse_draw()
		_puff_serial = puff_serial
	if exhale_serial >= 0:
		if exhale_serial > _exhale_serial:
			if not (_predicted_exhale and state == HAND):
				_exhale_delay = 0.18 if state == HAND else 0.0
			_predicted_exhale = false
		_exhale_serial = exhale_serial
	elif previous_state in [MOUTH, PINNED] and state == HAND:
		_exhale_delay = 0.18
		_predicted_exhale = true
	var in_mouth := state == MOUTH or state == PINNED
	_mouth.visible = in_mouth
	_hand.visible = state == HAND
	_view.visible = _camera.current and state != OFF
	if _motion != null and _motion.is_valid():
		_motion.kill()
	var target_position := VIEW_MOUTH if in_mouth else VIEW_HAND
	# Camera looks down -Z: the burning +Y end must point away from the face.
	var target_rotation := Vector3(-100, -8, -8) if in_mouth else Vector3(-30, 0, -55)
	if state == OFF:
		_view.position = VIEW_HAND
		_view.rotation_degrees = Vector3(-30, 0, -55)
	elif previous_state != state:
		if previous_state == OFF:
			_view.position = VIEW_HAND
			_view.rotation_degrees = Vector3(-30, 0, -55)
		_motion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_motion.tween_property(_view, "position", target_position, 0.48)
		_motion.tween_property(_view, "rotation_degrees", target_rotation, 0.48)
		_motion.tween_property(self, "_mouth_weight", 1.0 if in_mouth else 0.0, 0.48)
	_update_owner_layers()
	_mouth.set_lit(in_mouth)
	_hand.set_lit(state == HAND)
	_view.set_lit(_view.visible)


func _process(delta: float) -> void:
	var holding := _state == HAND
	_hand_weight = move_toward(_hand_weight, 1.0 if holding else 0.0, delta * 4.0)
	_hand_ik.interpolation = _hand_weight
	_grip.grip = _hand_weight
	_update_owner_layers()
	if _exhale_delay >= 0:
		_exhale_delay -= delta
		if _exhale_delay < 0:
			_world_exhale.burst()
			_view_exhale.burst()
			exhale_count += 1
	if _mouth == null or _state == OFF:
		return
	var mouth_pose := Transform3D(Basis.from_euler(Vector3(deg_to_rad(100), 0, 0)), Vector3(0.025, 0.06, 0.14))
	# A body-relative resting hand remains in the world when the camera tilts.
	var hand_pose: Transform3D = get_parent().global_transform * Transform3D(Basis.from_euler(Vector3(deg_to_rad(-70), 0, -0.2)), Vector3(-0.28, 1.05, -0.28))
	_hand_target.global_transform = preload("res://scripts/presentation/smoking_grip.gd").wrist_pose(hand_pose, true)
	var pose: Transform3D = hand_pose.interpolate_with(_head_attachment.global_transform * mouth_pose, _mouth_weight)
	_mouth.global_transform = pose
	_hand.global_transform = pose


func reset() -> void:
	_mouth_weight = 0.0
	show_state(_kind, OFF)
	puffs_consumed = 0
	_puff_serial = 0
	_exhale_serial = 0
	_predicted_exhale = false
	_exhale_delay = -1
	for plume: CPUParticles3D in [_world_exhale, _view_exhale]:
		plume.restart()
		plume.emitting = false
	for prop: SmokingProp in [_mouth, _hand, _view]:
		if is_instance_valid(prop):
			prop.set_burn_progress(0)


func _clear_props() -> void:
	for prop: SmokingProp in [_mouth, _hand, _view]:
		if is_instance_valid(prop):
			prop.queue_free()
	_mouth = null
	_hand = null
	_view = null


func _exit_tree() -> void:
	_clear_props()
	if is_instance_valid(_view_exhale):
		_view_exhale.queue_free()


func _update_owner_layers() -> void:
	if _mouth == null:
		return
	# Only the owning camera excludes this actor's external copies. Other
	# players retain their normal layer and remain visible to that camera.
	var local_view := _camera.current
	_camera.cull_mask &= ~PlayerViewLayers.EXTERNAL_BODY
	for prop: SmokingProp in [_mouth, _hand]:
		for geometry: GeometryInstance3D in prop.find_children("*", "GeometryInstance3D", true, false):
			geometry.layers = PlayerViewLayers.EXTERNAL_BODY if local_view and not (prop == _hand and _state == HAND and _camera.rotation.x < -0.45) else 1
	_view.visible = local_view and _state != OFF and not (_state == HAND and _camera.rotation.x < -0.45)
	# Visibility changes while looking down or changing cameras are not F events.
	# Keep the newly visible copy emitting instead of leaving it unlit forever.
	_mouth.set_lit(_mouth.visible)
	_hand.set_lit(_hand.visible)
	_view.set_lit(_view.visible)
	_world_exhale.layers = PlayerViewLayers.EXTERNAL_BODY if local_view else 1
	_view_exhale.visible = local_view
