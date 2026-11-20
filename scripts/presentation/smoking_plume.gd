extends CPUParticles3D
## Shared wisps for a burning tip or a short mouth exhalation.

const WISP := preload("res://scripts/presentation/smoking_wisp.gdshader")


func configure(kind: int, texture: Texture2D, exhaling: bool = false) -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	amount = 28 if exhaling else 32
	lifetime = 1.6 if exhaling else 2.8
	emitting = false
	one_shot = exhaling
	explosiveness = 0.72 if exhaling else 0.0
	preprocess = 0.0 if exhaling else 0.35
	direction = Vector3(0, 0.12, -1) if exhaling else Vector3.UP
	spread = 14.0 if exhaling else 18.0
	gravity = Vector3(0.018, 0.10, 0.0)
	initial_velocity_min = 0.45 if exhaling else 0.025
	initial_velocity_max = 0.70 if exhaling else 0.05
	scale_amount_min = 0.8 if exhaling else 0.4
	scale_amount_max = 1.5 if exhaling else 0.8
	angle_min = -180
	angle_max = 180
	angular_velocity_min = -25
	angular_velocity_max = 25
	local_coords = false
	visibility_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	var tint := Color(0.42, 0.43, 0.45) if kind == 1 else Color(0.92, 0.94, 0.95)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.55, 1.0])
	var opacity := 0.34 if exhaling else 0.50
	fade.colors = PackedColorArray([Color(tint, 0), Color(tint, opacity), Color(tint, opacity * 0.45), Color(tint, 0)])
	color_ramp = fade
	var expansion := Curve.new()
	expansion.add_point(Vector2(0, 0.12))
	expansion.add_point(Vector2(0.45, 0.55))
	expansion.add_point(Vector2(1, 1))
	scale_amount_curve = expansion
	var puff := QuadMesh.new()
	puff.size = Vector2(0.16, 0.18) if exhaling else Vector2(0.10, 0.12)
	var material := ShaderMaterial.new()
	material.shader = WISP
	material.set_shader_parameter("wisp", texture)
	material.set_shader_parameter("smoke_tint", Vector3(tint.r, tint.g, tint.b))
	puff.material = material
	mesh = puff


func burst() -> void:
	restart()
	emitting = true
