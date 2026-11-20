class_name SmokingProp
extends Node3D
## Origin is the unlit mouth end; +Y runs toward the ember.

@export_enum("Joint", "Cigar") var kind: int = 0
static var _fiber_textures: Dictionary = {}
var smoke: CPUParticles3D
var burn_progress: float = 0.0
var _burn_target: float = 0.0
var _heat: float = 0.25
var _lit: bool = false
var _body_mesh: MeshInstance3D
var _band_mesh: MeshInstance3D
var _tip: MeshInstance3D
var _ember_material: ShaderMaterial
var _length: float
var _base_length: float


func _ready() -> void:
	var cigar := kind == 1
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color.WHITE
	paper.albedo_texture = _fiber_texture(kind)
	paper.roughness = 0.94
	var body := CylinderMesh.new()
	body.top_radius = 0.010 if cigar else 0.004
	body.bottom_radius = body.top_radius
	body.height = 0.105 if cigar else 0.09
	body.radial_segments = 12
	var body_mesh := MeshInstance3D.new()
	body_mesh.position.y = body.height * 0.5
	body_mesh.mesh = body
	body_mesh.material_override = paper
	add_child(body_mesh)
	if cigar:
		var band := CylinderMesh.new()
		band.top_radius = 0.0105
		band.bottom_radius = 0.0105
		band.height = 0.012
		band.radial_segments = 12
		var band_mesh := MeshInstance3D.new()
		band_mesh.name = "Band"
		band_mesh.mesh = band
		var band_material := StandardMaterial3D.new()
		band_material.albedo_color = Color(0.41, 0.17, 0.09)
		band_material.roughness = 0.68
		band_mesh.material_override = band_material
		band_mesh.position.y = 0.0275
		add_child(band_mesh)
	_body_mesh = body_mesh
	_band_mesh = get_node_or_null("Band") as MeshInstance3D
	_base_length = body.height
	_length = _base_length
	var ember := CylinderMesh.new()
	ember.top_radius = 0.0105 if cigar else 0.0045
	ember.bottom_radius = ember.top_radius * 0.97
	ember.height = 0.008 if cigar else 0.006
	ember.radial_segments = 18
	_tip = MeshInstance3D.new()
	_tip.mesh = ember
	_ember_material = ShaderMaterial.new()
	_ember_material.shader = preload("res://scripts/presentation/smoking_ember.gdshader")
	_tip.material_override = _ember_material
	_tip.name = "Ember"
	_tip.position.y = body.height
	add_child(_tip)
	smoke = preload("res://scripts/presentation/smoking_plume.gd").new() as CPUParticles3D
	smoke.configure(kind, _smoke_texture())
	smoke.position.y = body.height + 0.003
	add_child(smoke)


func set_lit(is_lit: bool) -> void:
	_lit = is_lit
	if smoke != null and smoke.emitting != is_lit:
		smoke.emitting = is_lit


func set_burn_progress(progress: float, immediate: bool = false) -> void:
	_burn_target = clampf(progress, 0.0, 1.0)
	if immediate:
		burn_progress = _burn_target
		_update_burn_geometry()


func pulse_draw() -> void:
	_heat = 1.0


func _process(delta: float) -> void:
	_heat = move_toward(_heat, 0.22 if _lit else 0.0, delta * 0.65)
	_ember_material.set_shader_parameter("draw_heat", _heat)
	if not is_equal_approx(burn_progress, _burn_target):
		burn_progress = move_toward(burn_progress, _burn_target, delta * 0.9)
		_update_burn_geometry()


func _update_burn_geometry() -> void:
	_length = _base_length * lerpf(1.0, 0.18, burn_progress)
	(_body_mesh.mesh as CylinderMesh).height = _length
	_body_mesh.position.y = _length * 0.5
	_tip.position.y = _length
	smoke.position.y = _length + 0.003
	if _band_mesh != null:
		_band_mesh.visible = _length > 0.036


static func _fiber_texture(prop_kind: int) -> Texture2D:
	if _fiber_textures.has(prop_kind):
		return _fiber_textures[prop_kind]
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 71 if prop_kind == 0 else 113
	var base := Color(0.83, 0.80, 0.69) if prop_kind == 0 else Color(0.56, 0.32, 0.17)
	for y: int in 64:
		for x: int in 64:
			var grain := rng.randf_range(-0.07, 0.07)
			var fiber := 0.05 if x % 11 == 0 and y % 4 < 2 else 0.0
			image.set_pixel(x, y, Color(base.r + grain + fiber, base.g + grain + fiber, base.b + grain + fiber))
	var texture := ImageTexture.create_from_image(image)
	_fiber_textures[prop_kind] = texture
	return texture


static var _wisp_texture: Texture2D


static func _smoke_texture() -> Texture2D:
	if _wisp_texture != null:
		return _wisp_texture
	var image := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 152
	noise.frequency = 0.065
	noise.fractal_octaves = 4
	for y: int in 96:
		for x: int in 96:
			var uv := Vector2(x - 47.5, y - 47.5) / 47.5
			# Rounded overlapping lobes keep a readable cartoon silhouette, with
			# a soft curl and fine variation so repeated sprites do not look solid.
			var puff_a := exp(-((uv - Vector2(-0.18, -0.12)) * 2.1).length_squared())
			var puff_b := exp(-((uv - Vector2(0.24, 0.08)) * 2.7).length_squared())
			var puff_c := exp(-((uv - Vector2(-0.04, 0.36)) * 3.2).length_squared())
			var edge := 1.0 - smoothstep(0.65, 1.0, uv.length())
			var curl := sin(uv.y * 5.0 + uv.x * 3.0) * 0.18
			var strand := exp(-pow((uv.x - curl) * 4.0, 2.0)) * 0.18
			var density := 0.8 + noise.get_noise_2d(x, y) * 0.2
			var alpha := clampf((maxf(puff_a, maxf(puff_b, puff_c)) + strand) * edge * density, 0, 1)
			image.set_pixel(x, y, Color(1, 1, 1, alpha))
	_wisp_texture = ImageTexture.create_from_image(image)
	return _wisp_texture
