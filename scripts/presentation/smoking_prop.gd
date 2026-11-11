class_name SmokingProp
extends Node3D
## Reusable small prop: paper joint or wrapped tobacco cigar.

@export_enum("Joint", "Cigar") var kind: int = 0
static var _fiber_textures: Dictionary = {}
var smoke: CPUParticles3D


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
		band_mesh.mesh = band
		var band_material := StandardMaterial3D.new()
		band_material.albedo_color = Color(0.41, 0.17, 0.09)
		band_material.roughness = 0.68
		band_mesh.material_override = band_material
		band_mesh.position.y = -0.025
		add_child(band_mesh)
	var ember := SphereMesh.new()
	ember.radius = 0.0105 if cigar else 0.0045
	ember.height = 0.005
	var tip := MeshInstance3D.new()
	tip.mesh = ember
	var ember_material := StandardMaterial3D.new()
	ember_material.albedo_color = Color(0.92, 0.30, 0.08)
	ember_material.emission_enabled = true
	ember_material.emission = Color(0.8, 0.18, 0.03)
	ember_material.emission_energy_multiplier = 0.5
	tip.material_override = ember_material
	tip.position.y = body.height * 0.5
	add_child(tip)
	smoke = CPUParticles3D.new()
	smoke.amount = 9
	smoke.lifetime = 1.0
	smoke.emitting = false
	smoke.direction = Vector3.UP
	smoke.spread = 20.0
	smoke.gravity = Vector3(0.0, 0.11, 0.0)
	smoke.initial_velocity_min = 0.05
	smoke.initial_velocity_max = 0.10
	smoke.scale_amount_min = 0.22
	smoke.scale_amount_max = 0.55
	smoke.color = Color(0.72, 0.75, 0.76, 0.14)
	smoke.local_coords = false
	smoke.position.y = body.height * 0.5
	var puff := SphereMesh.new()
	puff.radius = 0.012
	puff.height = 0.024
	var puff_material := StandardMaterial3D.new()
	puff_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_material.albedo_color = Color(0.8, 0.83, 0.85, 0.14)
	puff.material = puff_material
	smoke.mesh = puff
	add_child(smoke)


func set_lit(is_lit: bool) -> void:
	if smoke != null:
		smoke.emitting = is_lit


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
