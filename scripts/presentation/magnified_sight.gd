class_name MagnifiedSight
extends MeshInstance3D

const FEED_SIZE := Vector2i(384, 384)

@export var magnification: float = 1.0
@export var eye_distance: float = 0.16

@onready var _glass := material_override as ShaderMaterial
@onready var _lens_height: float = (mesh as QuadMesh).size.y

var _feed: SubViewport
var _scope_camera: Camera3D
var _viewer: Camera3D
var _aim_recoil := Basis.IDENTITY


func _ready() -> void:
	process_priority = 1 # Sample the viewer after the player applies camera recoil.
	set_process(false)
	visibility_changed.connect(_on_visibility_changed)


func show_view(viewer: Camera3D, aim_recoil: Basis, weight: float) -> void:
	if not viewer.current or not is_visible_in_tree():
		hide_view()
		return
	if _feed == null:
		_create_feed()
	_viewer = viewer
	_aim_recoil = aim_recoil
	_glass.set_shader_parameter("scope_weight", weight)
	if not is_processing():
		_sync_camera()
		_feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		set_process(true)


func hide_view() -> void:
	if not is_processing():
		return
	set_process(false)
	_feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_glass.set_shader_parameter("scope_weight", 0.0)
	_viewer = null


func _process(_delta: float) -> void:
	if not is_instance_valid(_viewer) or not _viewer.current or not is_visible_in_tree():
		hide_view()
		return
	_sync_camera()


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		hide_view()


func _create_feed() -> void:
	_feed = SubViewport.new()
	_feed.name = "ScopeFeed"
	_feed.size = FEED_SIZE
	_feed.gui_disable_input = true
	_feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_feed)
	_scope_camera = Camera3D.new()
	_scope_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_feed.add_child(_scope_camera)
	_scope_camera.make_current()
	_glass.set_shader_parameter("scope_view", _feed.get_texture())


func _sync_camera() -> void:
	var eye := _viewer.get_camera_transform()
	var depth := maxf(-(eye.affine_inverse() * global_position).z, _viewer.near)
	# Compare the angular span of the displayed lens with the narrower feed.
	var half_span := _lens_height / (2.0 * depth * magnification)
	_scope_camera.set_perspective(rad_to_deg(2.0 * atan(half_span)), _viewer.near, _viewer.far)
	_scope_camera.global_transform = Transform3D(eye.basis * _aim_recoil, eye.origin)
	_scope_camera.cull_mask = _viewer.cull_mask & ~(PlayerViewLayers.FIRST_PERSON | PlayerViewLayers.EXTERNAL_BODY)
	_scope_camera.environment = _viewer.environment
	_scope_camera.attributes = _viewer.attributes
