class_name SmokingProp
extends Node3D
## Origin is the unlit mouth end; +Y runs toward the ember.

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
		band_mesh.mesh = band
		var band_material := StandardMaterial3D.new()
		band_material.albedo_color = Color(0.41, 0.17, 0.09)
		band_material.roughness = 0.68
		band_mesh.material_override = band_material
		band_mesh.position.y = 0.0275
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
	tip.name = "Ember"
	tip.position.y = body.height
	add_child(tip)
	smoke = CPUParticles3D.new()
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.amount = 26
	smoke.lifetime = 2.8
	smoke.emitting = false
	smoke.direction = Vector3.UP
	smoke.spread = 18.0
	smoke.gravity = Vector3(0.018, 0.065, 0.0)
	smoke.initial_velocity_min = 0.018
	smoke.initial_velocity_max = 0.035
	smoke.scale_amount_min = 0.35
	smoke.scale_amount_max = 0.7
	smoke.angle_min = -180.0
	smoke.angle_max = 180.0
	smoke.angular_velocity_min = -25.0
	smoke.angular_velocity_max = 25.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.55, 1.0])
	var tint := Color(0.42, 0.43, 0.45) if cigar else Color(0.92, 0.94, 0.95)
	fade.colors = PackedColorArray([Color(tint, 0), Color(tint, 0.38), Color(tint, 0.18), Color(tint, 0)])
	smoke.color_ramp = fade
	var expansion := Curve.new()
	expansion.add_point(Vector2(0, 0.12))
	expansion.add_point(Vector2(0.45, 0.55))
	expansion.add_point(Vector2(1, 1))
	smoke.scale_amount_curve = expansion
	smoke.local_coords = false
	smoke.position.y = body.height
	var puff := QuadMesh.new()
	puff.size = Vector2(0.10, 0.12)
	var puff_material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D wisp;
uniform vec3 smoke_tint = vec3(0.9);
void vertex() {
 float angle = INSTANCE_CUSTOM.x;
 VERTEX.xy = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * VERTEX.xy;
 vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
 MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * scale.x, INV_VIEW_MATRIX[1] * scale.y, INV_VIEW_MATRIX[2] * scale.z, MODEL_MATRIX[3]);
}
void fragment() {
 ALBEDO = smoke_tint;
 ALPHA = texture(wisp, UV).a * COLOR.a;
}
"""
	puff_material.shader = shader
	puff_material.set_shader_parameter("wisp", _smoke_texture())
	puff_material.set_shader_parameter("smoke_tint", Vector3(tint.r, tint.g, tint.b))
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
