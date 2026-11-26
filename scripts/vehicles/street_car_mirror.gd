class_name StreetCarMirror
extends MeshInstance3D
## Low-resolution rear view used only while the player is in the cabin.

const REFRESH_INTERVAL := 1.0 / 20.0

var side: float = 1.0
var horizontal_face := false
var _refresh := 0.0

@onready var _view: SubViewport = $RearView
@onready var _camera: Camera3D = $RearView/Camera3D
@onready var _glass := material_override as ShaderMaterial


func _ready() -> void:
	set_process(false)
	if horizontal_face:
		_glass.set_shader_parameter(&"horizontal_face", true)
		_view.size = Vector2i(192, roundi(192.0 * mesh.get_aabb().size.y / mesh.get_aabb().size.x))


func set_live(enabled: bool) -> void:
	if enabled == is_processing():
		return
	set_process(enabled)
	_glass.set_shader_parameter(&"live_view", enabled)
	if enabled:
		_glass.set_shader_parameter(&"rear_view", _view.get_texture())
		_refresh = 0.0
		_process(0.0)
	else:
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh += REFRESH_INTERVAL
	# The camera sits outside the door skin and covers the lane beside the car.
	var aim := Basis.looking_at(Vector3(-side * 0.25, -0.085, 1.0))
	_camera.global_transform = global_transform * Transform3D(aim, Vector3(-side * 0.060, 0.008, 0.032))
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
