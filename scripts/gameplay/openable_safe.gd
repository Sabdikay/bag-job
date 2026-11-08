class_name OpenableSafe
extends CarryableSafe
## Host advances the imported clip. Peers use the replicated time for the same door pose.

const OPEN_ANIMATION: StringName = &"Open"
const OPEN_REACH: float = 2.5

@onready var _animation: AnimationPlayer = $Model/AnimationPlayer
@onready var _door_panel: MeshInstance3D = $"Model/Safe Body/Door Pivot/Door Panel"
@onready var _door_collision: CollisionShape3D = $DoorCollision
@onready var _lock: Area3D = $Lock

var opening_time: float = 0.0
var _opening: bool = false
var _clip_length: float
var _applied_time: float
var _door_center: Vector3
var _door_query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	super._ready()
	_animation.assigned_animation = OPEN_ANIMATION
	_clip_length = _animation.get_animation(OPEN_ANIMATION).length
	_door_center = _door_panel.get_aabb().get_center()
	_door_query.shape = _door_collision.shape
	_door_query.collision_mask = collision_mask | CarryableLoot.PHYSICS_LAYER
	_door_query.exclude = [get_rid()]
	_animation.seek(0.0, true, true)
	_door_collision.transform = _door_transform()


func _physics_process(delta: float) -> void:
	_opening = _opening and _has_authority()
	var target_time: float = clampf(opening_time, 0.0, _clip_length)
	if _opening:
		target_time = minf(target_time + delta, _clip_length)
	if target_time != _applied_time:
		_apply_door_pose(target_time)
	super._physics_process(delta)


func request_open(actor: CharacterBody3D) -> bool:
	if not _has_authority() or _opening or opening_time > 0.0 or is_being_carried():
		return false
	if not is_instance_valid(actor) or not actor.is_inside_tree():
		return false
	if actor.global_position.distance_to(_lock.global_position) > OPEN_REACH:
		return false
	_opening = true
	return true


func request_handle(actor: CharacterBody3D, handle: Node3D) -> bool:
	return not _opening and super.request_handle(actor, handle)


func _apply_door_pose(time: float) -> void:
	_animation.seek(time, true, true)
	var next_pose: Transform3D = _door_transform()
	if _opening and not next_pose.is_equal_approx(_door_collision.transform):
		_door_query.transform = global_transform * next_pose
		if not get_world_3d().direct_space_state.intersect_shape(_door_query, 1).is_empty():
			_animation.seek(_applied_time, true, true)
			return
	_door_collision.transform = next_pose
	_applied_time = time
	_lock.set_collision_layer_value(1, time == 0.0)
	if _opening:
		opening_time = time
		_opening = time < _clip_length


func _door_transform() -> Transform3D:
	var panel: Transform3D = global_transform.affine_inverse() * _door_panel.global_transform
	return Transform3D(panel.basis.orthonormalized(), panel * _door_center)
