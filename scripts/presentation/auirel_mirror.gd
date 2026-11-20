extends MeshInstance3D

@onready var _view: SubViewport = $Reflection
@onready var _camera: Camera3D = $Reflection/Camera3D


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
