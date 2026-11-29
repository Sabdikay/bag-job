extends MeshInstance3D

@onready var _view: SubViewport = $Reflection
@onready var _camera: Camera3D = $Reflection/Camera3D
@onready var _glass: CollisionShape3D = $BlastGlass/Bounds

var broken: bool = false


func _ready() -> void:
	add_to_group("blast_glass")


func get_glass_collision() -> CollisionShape3D:
	return _glass


func break_glass(blast_origin: Vector3) -> bool:
	if broken or not multiplayer.is_server() or not is_multiplayer_authority():
		return false
	broken = true
	hide()
	set_process(false)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_glass.set_deferred("disabled", true)
	AuirelGlassShards.burst(get_parent_node_3d(), _glass, 54, blast_origin)
	return true


func _process(_delta: float) -> void:
	var viewer := get_viewport().get_camera_3d()
	if viewer == null:
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var eye := to_local(viewer.get_camera_transform().origin)
	if eye.z < 0.05 or eye.length_squared() > 400.0:
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	# The glass is the near plane of an off-centre frustum from the virtual eye.
	# Clipping here also removes the wall between the virtual eye and the glass.
	_camera.global_transform = global_transform * Transform3D(
		Basis(Vector3.UP, PI), Vector3(eye.x, eye.y, -eye.z))
	_camera.set_frustum((mesh as QuadMesh).size.y, Vector2(eye.x, -eye.y), eye.z, eye.z + 60.0)
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
