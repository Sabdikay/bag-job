class_name GrenadeBurst
extends Node3D

const SMOKE_RADIUS := 3.8
const SMOKE_TIME := 17.0
const EFFECT_LIFETIMES: Array[float] = [3.15, SMOKE_TIME + 2.5, 1.75]
const FragVisual := preload("res://scripts/presentation/frag_blast_visual.gd")
const FLASH_TEXTURE := preload("res://assets/weapons/cartoon_grenades/fx/flash_glow.png")
const AUDIO: Array[String] = [
	"res://assets/audio/grenades/frag.wav",
	"res://assets/audio/grenades/smoke.wav",
	"res://assets/audio/grenades/flash.wav",
]
var kind: int
var vehicle_blast := false
var _age := 0.0


func _ready() -> void:
	var frag := kind == GrenadeModel.Kind.FRAG
	var sound := AudioStreamPlayer3D.new()
	sound.stream = load(AUDIO[kind]) as AudioStream
	sound.bus = &"SFX"
	sound.unit_size = 5.0 if frag else 3.5
	sound.max_distance = 60.0 if frag else 45.0
	if vehicle_blast:
		sound.pitch_scale = 0.80
		sound.unit_size = 8.0
	add_child(sound)
	sound.play()
	if frag:
		var visual := FragVisual.new()
		visual.vehicle_blast = vehicle_blast
		add_child(visual)
	elif kind == GrenadeModel.Kind.SMOKE:
		add_to_group("grenade_smoke")
		_cloud(Color(0.64, 0.66, 0.65), true)
	else:
		_flash_pop()
		_cloud(Color(0.76, 0.82, 0.87), false)
		_flash_sparks()


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= EFFECT_LIFETIMES[kind]:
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


func _flash_pop() -> void:
	var color := Color(0.88, 0.95, 1)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 5.0
	light.omni_range = 8.0
	add_child(light)
	create_tween().tween_property(light, "light_energy", 0.0, 0.24)
	var glow := ShaderMaterial.new()
	glow.shader = FragVisual.PLUME_SHADER
	glow.set_shader_parameter("puff_profile", FLASH_TEXTURE)
	glow.set_shader_parameter("smoke_profile", 1.0)
	glow.set_shader_parameter("soot", Vector3(color.r, color.g, color.b) * 1.6)
	glow.set_shader_parameter("lit_dust", Vector3(color.r, color.g, color.b) * 2.4)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.87
	quad.material = glow
	var core := MeshInstance3D.new()
	core.mesh = quad
	core.position.y = 0.08
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)
	var bloom := create_tween().set_parallel()
	bloom.tween_property(core, "scale", Vector3.ONE * 3.2, 0.22)
	bloom.tween_method(func(alpha: float) -> void: glow.set_shader_parameter(&"opacity_scale", alpha), 1.0, 0.0, 0.18)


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
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.16, 0.62, 1.0])
	fade.colors = PackedColorArray([Color(tint, 0), Color(tint, 0.87), Color(tint, 0.64), Color(tint, 0)])
	puff.color_ramp = fade
	puff.mesh = _smoke_mesh(Vector2(3.6, 2.9) if lasting else Vector2(1.25, 1.0), tint)
	add_child(puff)


static func add_canister_vapor(canister: Node3D, smoke: bool) -> void:
	var vapor := CPUParticles3D.new()
	vapor.name = "CanisterVapor"
	vapor.position.y = 0.069 * GrenadeModel.GAMEPLAY_SCALE
	vapor.amount = 20 if smoke else 12
	vapor.lifetime = 0.85
	vapor.direction = Vector3.UP
	vapor.spread = 21.0 if smoke else 38.0
	vapor.initial_velocity_min = 0.5
	vapor.initial_velocity_max = 1.25
	vapor.gravity = Vector3.UP * 0.19
	vapor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.17, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.54), Color(1, 1, 1, 0)])
	vapor.color_ramp = fade
	vapor.mesh = _smoke_mesh(Vector2(0.42, 0.40), Color(0.83, 0.84, 0.83))
	canister.add_child(vapor)
	var duration := SMOKE_TIME - 1.0 if smoke else 1.1
	var settle := canister.create_tween()
	settle.tween_interval(duration)
	settle.tween_property(vapor, "emitting", false, 0.0)
	settle.tween_interval(vapor.lifetime)
	settle.tween_callback(canister.queue_free)


static func _smoke_mesh(size: Vector2, tint: Color) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = size
	var material := ShaderMaterial.new()
	material.shader = FragVisual.PLUME_SHADER
	var smoke_color := Vector3(tint.r, tint.g, tint.b)
	material.set_shader_parameter("soot", smoke_color * 0.72)
	material.set_shader_parameter("lit_dust", smoke_color * 1.06)
	material.set_shader_parameter("puff_profile", FragVisual.SMOKE_TEXTURE)
	material.set_shader_parameter("smoke_profile", 0.8)
	mesh.material = material
	return mesh


func _flash_sparks() -> void:
	var particles := CPUParticles3D.new()
	particles.amount = 12
	particles.lifetime = 0.44
	particles.one_shot = true
	particles.explosiveness = 1
	particles.direction = Vector3.UP
	particles.spread = 100
	particles.initial_velocity_min = 1.5
	particles.initial_velocity_max = 4.0
	particles.gravity = Vector3.DOWN * 6
	particles.mesh = FragVisual.spark_mesh(Color(0.9, 0.95, 1.0), Vector2(0.050, 0.13))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
