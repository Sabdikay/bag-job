extends RayCast3D
## Projects along the module's forward axis, parallel to the barrel.

@onready var _beam: MeshInstance3D = $Beam
@onready var _spot: MeshInstance3D = $Spot


func _ready() -> void:
	collision_mask = 1 | CarryableLoot.PHYSICS_LAYER
	visibility_changed.connect(_update_projection)
	_update_projection()


func _update_projection() -> void:
	var holder := PlayerViewLayers.weapon_holder(self)
	var projecting := is_visible_in_tree() and PlayerViewLayers.uses_weapon_view(self, holder)
	set_physics_process(projecting)
	if not projecting:
		_beam.hide()
		_spot.hide()
		return
	clear_exceptions()
	if holder != null:
		add_exception(holder)


func _physics_process(_delta: float) -> void:
	force_raycast_update()
	var hit := is_colliding()
	var end := to_local(get_collision_point()) if hit else target_position
	var distance := end.length()
	_beam.visible = distance > 0.001
	if _beam.visible:
		_beam.position = end * 0.5
		_beam.scale.y = distance
	_spot.visible = hit
	if hit:
		_spot.global_position = get_collision_point() + get_collision_normal() * 0.004
