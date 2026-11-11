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


func setup(skeleton: Skeleton3D, camera: Camera3D) -> void:
	_camera = camera
	_head_attachment = BoneAttachment3D.new()
	_head_attachment.bone_name = &"Head"
	_head_attachment.name = "SmokeMouth"
	skeleton.add_child(_head_attachment)
	_hand_attachment = BoneAttachment3D.new()
	_hand_attachment.bone_name = &"RightHand"
	_hand_attachment.name = "SmokeHand"
	skeleton.add_child(_hand_attachment)


func show_state(kind: int, state: int) -> void:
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
			_mouth.position = Vector3(0.0, 0.06, 0.14)
			_mouth.rotation_degrees.x = 75.0
			_hand.position = Vector3(0.0, 0.05, 0.0)
			_hand.rotation_degrees = Vector3(0.0, 0.0, 70.0)
	_state = state
	if _mouth == null:
		return
	var in_mouth := state == MOUTH or state == PINNED
	_mouth.visible = in_mouth
	_hand.visible = state == HAND
	_view.visible = _camera.current and state != OFF
	_view.position = Vector3(-0.035, -0.21, -0.38) if in_mouth else Vector3(0.24, -0.26, -0.43)
	_view.rotation_degrees = Vector3(75, 0, 0) if in_mouth else Vector3(0, 0, 70)
	_mouth.set_lit(in_mouth)
	_hand.set_lit(state == HAND)
	_view.set_lit(_view.visible)


func reset() -> void:
	show_state(_kind, OFF)


func _clear_props() -> void:
	for prop: SmokingProp in [_mouth, _hand, _view]:
		if is_instance_valid(prop):
			prop.queue_free()
	_mouth = null
	_hand = null
	_view = null


func _exit_tree() -> void:
	_clear_props()
