extends Node3D
## Short fire and embers over a slower plume and a low burst of surface dust.

const PLUME_SHADER := preload("res://scripts/presentation/frag_plume.gdshader")
const FIRE_TEXTURE := preload("res://assets/weapons/cartoon_grenades/fx/fire_puff.png")
const SMOKE_TEXTURE := preload("res://assets/weapons/cartoon_grenades/fx/smoke_puff.png")
const SCORCH_TEXTURE := preload("res://assets/weapons/cartoon_grenades/fx/scorch.png")
const SPARK_TEXTURE := preload("res://assets/weapons/cartoon_grenades/fx/spark.png")

var vehicle_blast := false


func _ready() -> void:
	var light := OmniLight3D.new()
	light.position.y = 0.23
	light.light_color = Color(1.0, 0.72, 0.43)
	light.light_energy = 19.0 if vehicle_blast else 12.5
	light.omni_range = 17.0 if vehicle_blast else 13.0
	add_child(light)
	create_tween().tween_property(light, "light_energy", 0.0, 0.19).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	var size := 1.45 if vehicle_blast else 1.0
	_plume(&"Fireball", Vector3.UP * 0.28, 25, 0.42, 2.35 * size, 5.8 * size, 1.0)
	_plume(&"RisingSmoke", Vector3.UP * 0.38, 40, 2.5, 2.45 * size, 3.3 * size, 0.0)
	_embers()
	var surface := _floor_below()
	if surface.is_finite():
		_ground_dust(to_local(surface))
		if RenderingServer.get_current_rendering_method() != &"gl_compatibility":
			_scorch(to_local(surface))


func _plume(label: StringName, origin: Vector3, count: int, duration: float, size: float, speed: float, heat: float) -> void:
	var puff := _oneshot(label, count, duration)
	puff.position = origin
	puff.explosiveness = 0.93 if heat > 0.9 else 0.84
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puff.emission_sphere_radius = 0.24
	puff.direction = Vector3.UP
	puff.spread = 76.0 if heat > 0.9 else 58.0
	puff.initial_velocity_min = 0.4
	puff.initial_velocity_max = speed
	puff.damping_min = 1.6 if heat > 0.9 else 0.78
	puff.damping_max = 2.9 if heat > 0.9 else 1.25
	puff.gravity = Vector3.UP * (0.9 if heat > 0.9 else 0.34)
	puff.angle_min = -180.0
	puff.angle_max = 180.0
	puff.angular_velocity_min = -36.0
	puff.angular_velocity_max = 36.0
	puff.scale_amount_min = 0.52
	puff.scale_amount_max = 1.34
	puff.scale_amount_curve = _curve(Vector3(0.30, 0.91, 1.4))
	puff.color_ramp = _fade(0.98 if heat > 0.9 else 0.66, 0.045 if heat > 0.9 else 0.13)
	puff.mesh = _billboard(size, heat, Color(0.025, 0.022, 0.020), Color(0.15, 0.125, 0.105))
	_emit(puff)


func _ground_dust(origin: Vector3) -> void:
	var dust := _oneshot(&"SurfaceDust", 40, 1.55)
	dust.position = origin + Vector3.UP * 0.13
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for index: int in dust.amount:
		var angle := TAU * index / dust.amount
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		points.append(radial * 0.34)
		normals.append((radial + Vector3.UP * 0.19).normalized())
	dust.emission_points = points
	dust.emission_normals = normals
	dust.direction = Vector3.BACK
	dust.spread = 12.0
	dust.initial_velocity_min = 3.2
	dust.initial_velocity_max = 7.2
	dust.damping_min = 2.0
	dust.damping_max = 3.3
	dust.gravity = Vector3.UP * 0.04
	dust.angle_min = -180.0
	dust.angle_max = 180.0
	dust.scale_amount_curve = _curve(Vector3(0.36, 0.94, 1.48))
	dust.color_ramp = _fade(0.58, 0.10)
	dust.mesh = _billboard(1.7, 0.0, Color(0.10, 0.078, 0.055), Color(0.32, 0.24, 0.17))
	_emit(dust)


func _embers() -> void:
	var sparks := _oneshot(&"Embers", 54, 0.76)
	sparks.position.y = 0.17
	sparks.direction = Vector3.UP
	sparks.spread = 87.0
	sparks.initial_velocity_min = 2.0
	sparks.initial_velocity_max = 12.0
	sparks.gravity = Vector3.DOWN * 8.8
	sparks.scale_amount_min = 0.45
	sparks.scale_amount_max = 1.35
	sparks.scale_amount_curve = _curve(Vector3(1.0, 0.48, 0.02))
	sparks.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	sparks.mesh = spark_mesh(Color(1.0, 0.58, 0.22), Vector2(0.038, 0.15))
	_emit(sparks)


static func spark_mesh(tint: Color, size: Vector2) -> QuadMesh:
	var spark := QuadMesh.new()
	spark.size = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	material.albedo_texture = SPARK_TEXTURE
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark.material = material
	return spark


func _scorch(origin: Vector3) -> void:
	var mark := Decal.new()
	mark.name = "Scorch"
	mark.position = origin + Vector3.UP * 0.015
	mark.size = Vector3(1.95, 0.15, 1.95)
	mark.texture_albedo = SCORCH_TEXTURE
	mark.modulate.a = 0.85
	add_child(mark)
	create_tween().tween_property(mark, "modulate:a", 0.0, 0.9).set_delay(2.2)


func _floor_below() -> Vector3:
	var start := global_position + Vector3.UP * 0.18
	var query := PhysicsRayQueryParameters3D.create(start, global_position + Vector3.DOWN * 0.65, 1 | CarryableLoot.PHYSICS_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and (hit.normal as Vector3).y > 0.7:
		return hit.position
	return Vector3.INF


func _oneshot(label: StringName, count: int, duration: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.name = label
	particles.one_shot = true
	particles.emitting = false
	particles.explosiveness = 1.0
	particles.amount = count
	particles.lifetime = duration
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particles


func _emit(particles: CPUParticles3D) -> void:
	add_child(particles)
	particles.emitting = true


func _billboard(size: float, heat: float, shadow: Color, highlight: Color) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size * 0.84)
	var material := ShaderMaterial.new()
	material.shader = PLUME_SHADER
	material.set_shader_parameter("soot", Vector3(shadow.r, shadow.g, shadow.b))
	material.set_shader_parameter("lit_dust", Vector3(highlight.r, highlight.g, highlight.b))
	material.set_shader_parameter("heat", heat)
	material.set_shader_parameter("puff_profile", FIRE_TEXTURE if heat > 0.9 else SMOKE_TEXTURE)
	mesh.material = material
	return mesh


func _fade(peak: float, rise: float) -> Gradient:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, rise, 0.57, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, peak), Color(1, 1, 1, peak * 0.75), Color(1, 1, 1, 0.0)])
	return fade


func _curve(values: Vector3) -> Curve:
	var curve := Curve.new()
	curve.max_value = 1.6
	curve.add_point(Vector2(0, values.x))
	curve.add_point(Vector2(0.29, values.y))
	curve.add_point(Vector2(1, values.z))
	return curve
