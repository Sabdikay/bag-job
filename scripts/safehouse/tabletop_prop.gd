extends PhysicalFurniture

const WORLD_LAYER := 1
const SUPPORT_REACH := 0.12

@onready var _table := get_parent() as PhysicalFurniture


func _ready() -> void:
	super._ready()
	set_contact_exception(_table, true)
	sleeping_state_changed.connect(_on_sleeping_state_changed)


func _is_pickup_locked() -> bool:
	# The mounted prop follows the table, but the player can still pick it up.
	return top_level and super._is_pickup_locked()


func try_pick_up(actor: CharacterBody3D, view: Camera3D, anchor: Node3D) -> bool:
	if not super.try_pick_up(actor, view, anchor):
		return false
	if not top_level:
		_set_mounted(false)
	return true


func _on_sleeping_state_changed() -> void:
	if top_level and sleeping:
		_mount_if_supported.call_deferred()


func _mount_if_supported() -> void:
	if not is_inside_tree() or not _has_authority() or not top_level or not sleeping:
		return
	var center := _collision.global_position
	var support := PhysicsRayQueryParameters3D.create(
		center, center + Vector3.DOWN * SUPPORT_REACH, collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(support)
	if hit.get("collider") == _table and (hit.normal as Vector3).dot(Vector3.UP) > 0.9:
		_set_mounted(true)


func _set_mounted(mounted: bool) -> void:
	var pose := global_transform
	if mounted:
		freeze = true
	top_level = not mounted
	global_transform = pose
	set_contact_exception(_table, mounted)
	set_collision_layer_value(WORLD_LAYER, not mounted)
	if not mounted:
		freeze = false
	reset_physics_interpolation()
