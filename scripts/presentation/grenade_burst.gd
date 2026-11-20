class_name GrenadeBurst
extends Node3D

const SMOKE_RADIUS := 3.8
const SMOKE_TIME := 12.0
const AUDIO: Array[String] = [
	"res://assets/audio/grenades/frag.wav",
	"res://assets/audio/grenades/smoke.wav",
	"res://assets/audio/grenades/flash.wav",
]
var kind: int
var _age := 0.0


func _ready() -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = load(AUDIO[kind]) as AudioStream
	sound.bus = &"SFX"
	sound.unit_size = 3.5
	sound.max_distance = 45.0
	add_child(sound)
	sound.play()
	if kind == GrenadeModel.Kind.SMOKE:
		add_to_group("grenade_smoke")
		_cloud(Color(0.64, 0.66, 0.65), true)
	else:
		var frag := kind == GrenadeModel.Kind.FRAG
		_pop_light(Color(1, 0.49, 0.20) if frag else Color(0.88, 0.95, 1))
		_cloud(Color(0.54, 0.39, 0.28) if frag else Color(0.76, 0.82, 0.87), false)
		_sparks(frag)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= (SMOKE_TIME + 2.5 if kind == GrenadeModel.Kind.SMOKE else 1.75):
		queue_free()
	elif kind == GrenadeModel.Kind.SMOKE and _age >= SMOKE_TIME - 2.6:
		($Cloud as CPUParticles3D).emitting = false


func smoke_radius() -> float:
	return SMOKE_RADIUS * smoothstep(0.0, 1.2, _age) * (1.0 - smoothstep(SMOKE_TIME - 2.0, SMOKE_TIME + 0.9, _age))


func smoke_center() -> Vector3:
	return global_position + Vector3.UP * 1.15


static func blocks_sight(observer: Node3D, eye: Vector3, target: Vector3) -> bool:
	for cloud: GrenadeBurst in observer.get_tree().get_nodes_in_group("grenade_smoke"):
		if cloud.get_world_3d() != observer.get_world_3d():
			continue
		var center := cloud.smoke_center()
		var closest := Geometry3D.get_closest_point_to_segment(center, eye, target)
		var radius := cloud.smoke_radius()
		if radius > 0.8 and center.distance_squared_to(closest) < radius * radius:
			return true
	return false


static func density_at(observer: Node3D, point: Vector3) -> float:
	var density := 0.0
	for cloud: GrenadeBurst in observer.get_tree().get_nodes_in_group("grenade_smoke"):
		if cloud.get_world_3d() != observer.get_world_3d():
			continue
		var radius := cloud.smoke_radius()
		if radius > 0.1:
			density = maxf(density, (1.0 - smoothstep(radius * 0.52, radius, point.distance_to(cloud.smoke_center()))) * smoothstep(0.1, 2.4, radius))
	return density


func _pop_light(color: Color) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 5.0
	light.omni_range = 8.0
	add_child(light)
	create_tween().tween_property(light, "light_energy", 0.0, 0.24)
	var ball := SphereMesh.new()
	ball.radius = 0.21
	ball.height = 0.42
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(color, 0.94)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ball.material = glow
	var core := MeshInstance3D.new()
	core.mesh = ball
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)
	var bloom := create_tween().set_parallel()
	bloom.tween_property(core, "scale", Vector3.ONE * 4.0, 0.22)
	bloom.tween_property(glow, "albedo_color:a", 0.0, 0.18)


func _cloud(tint: Color, lasting: bool) -> void:
	var puff := CPUParticles3D.new()
	puff.name = "Cloud"
	puff.position.y = 0.24 if lasting else 0.04
	puff.amount = 76 if lasting else 24
	puff.lifetime = 3.9 if lasting else 1.18
	puff.preprocess = 0.85 if lasting else 0.0
	puff.one_shot = not lasting
	puff.explosiveness = 0.0 if lasting else 0.92
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puff.emission_sphere_radius = 1.2 if lasting else 0.15
	puff.direction = Vector3.UP
	puff.spread = 84
	puff.gravity = Vector3.UP * 0.05
	puff.initial_velocity_min = 0.36
	puff.initial_velocity_max = 0.94 if lasting else 1.8
	puff.angle_min = -180
	puff.angle_max = 180
	puff.angular_velocity_min = -18
	puff.angular_velocity_max = 18
	puff.scale_amount_min = 0.65
	puff.scale_amount_max = 1.3
	puff.visibility_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 9, 12))
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.16, 0.62, 1.0])
	fade.colors = PackedColorArray([Color(tint, 0), Color(tint, 0.87), Color(tint, 0.64), Color(tint, 0)])
	puff.color_ramp = fade
	var mesh := QuadMesh.new()
	mesh.size = Vector2(3.6, 2.9) if lasting else Vector2(1.25, 1.0)
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/presentation/smoking_wisp.gdshader")
	material.set_shader_parameter("wisp", SmokingProp._smoke_texture())
	material.set_shader_parameter("smoke_tint", Vector3(tint.r, tint.g, tint.b))
	mesh.material = material
	puff.mesh = mesh
	add_child(puff)


func _sparks(frag: bool) -> void:
	var particles := CPUParticles3D.new()
	particles.amount = 27 if frag else 12
	particles.lifetime = 0.44
	particles.one_shot = true
	particles.explosiveness = 1
	particles.direction = Vector3.UP
	particles.spread = 100
	particles.initial_velocity_min = 1.5
	particles.initial_velocity_max = 7.0 if frag else 4.0
	particles.gravity = Vector3.DOWN * 6
	var chip := BoxMesh.new()
	chip.size = Vector3(0.025, 0.022, 0.09)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1, 0.56, 0.22) if frag else Color(0.90, 0.95, 1.0)
	chip.material = material
	particles.mesh = chip
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
