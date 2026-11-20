class_name AuirelRearDoors
extends Node3D

const SWING_DURATION: float = 0.65
const INTERACTION_REACH: float = 3.5

@export var starts_open: bool = true
@export_range(65.0, 100.0, 1.0) var open_angle_degrees: float = 95.0

var open_fraction: float
var target_open: bool

@onready var _left: AnimatableBody3D = $LeftHinge
@onready var _right := get_node_or_null("RightHinge") as AnimatableBody3D

var _applied_fraction: float
var _swing_query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	target_open = starts_open
	open_fraction = 1.0 if starts_open else 0.0
	var excluded: Array[RID] = [_left.get_rid()]
	_swing_query.collision_mask = _left.collision_mask | CarryableLoot.PHYSICS_LAYER
	if _right != null:
		excluded.append(_right.get_rid())
		_swing_query.collision_mask |= _right.collision_mask
	_swing_query.exclude = excluded
	_apply_pose()


func _physics_process(delta: float) -> void:
	var goal := 1.0 if target_open else 0.0
	if open_fraction != goal and _has_authority():
		var next_fraction := move_toward(open_fraction, goal, delta / SWING_DURATION)
		var space := get_world_3d().direct_space_state
		var angle := next_fraction * deg_to_rad(open_angle_degrees)
		if _can_swing(space, _left, angle) and (_right == null or _can_swing(space, _right, -angle)):
			open_fraction = next_fraction
	if _applied_fraction != open_fraction:
		_apply_pose()


func request_toggle(actor: CharacterBody3D) -> bool:
	if not _has_authority():
		return false
	if not is_instance_valid(actor) or not actor.is_inside_tree():
		return false
	if global_position.distance_to(actor.global_position) > INTERACTION_REACH:
		return false
	target_open = not target_open
	return true


func get_prompt() -> String:
	if _right == null:
		return "E — Close door" if target_open else "E — Open door"
	return "E — Close doors" if target_open else "E — Open doors"


func _has_authority() -> bool:
	var peer := multiplayer.multiplayer_peer
	if peer != null and peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	return multiplayer.is_server() and is_multiplayer_authority()


func _can_swing(space: PhysicsDirectSpaceState3D, hinge: AnimatableBody3D, angle: float) -> bool:
	var pose := global_transform * Transform3D(Basis(Vector3.UP, angle), hinge.position)
	for child: Node in hinge.get_children():
		var collider := child as CollisionShape3D
		if collider == null or collider.disabled:
			continue
		_swing_query.shape = collider.shape
		_swing_query.transform = pose * collider.transform
		if not space.intersect_shape(_swing_query, 1).is_empty():
			return false
	return true


func _apply_pose() -> void:
	_left.rotation.y = open_fraction * deg_to_rad(open_angle_degrees)
	if _right != null:
		_right.rotation.y = -_left.rotation.y
	_applied_fraction = open_fraction
