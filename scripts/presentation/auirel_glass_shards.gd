class_name AuirelGlassShards
extends RefCounted

const BREAK_SOUND := preload("res://assets/audio/glass/glass_break.mp3")


static func burst(parent: Node3D, volume: CollisionShape3D, amount: int, blast_origin: Vector3 = Vector3.INF) -> void:
	var glass_box := volume.shape as BoxShape3D
	burst_at(parent, volume.global_transform, glass_box.size, amount, blast_origin)


static func burst_at(parent: Node3D, pose: Transform3D, size: Vector3, amount: int,
		blast_origin: Vector3 = Vector3.INF, play_sound := true) -> void:
	var blast := blast_origin.is_finite()
	if play_sound:
		var sound := AudioStreamPlayer3D.new()
		sound.name = "GlassBreakSound"
		sound.stream = BREAK_SOUND
		sound.bus = &"SFX"
		sound.volume_db = -10.0 if blast else -4.0
		sound.unit_size = 7.0
		sound.max_distance = 35.0
		sound.position = parent.to_local(pose.origin)
		parent.add_child(sound)
		sound.finished.connect(sound.queue_free)
		sound.play()
	var shards := CPUParticles3D.new()
	shards.amount = amount
	shards.name = "GlassShards"
	shards.lifetime = 0.98 if blast else 0.65
	shards.one_shot = true
	shards.explosiveness = 1.0
	shards.emitting = false
	shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shards.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	shards.emission_box_extents = size * 0.46
	pose = pose.orthonormalized()
	shards.top_level = true
	shards.direction = Vector3.UP
	if blast:
		var spray := (pose.origin - blast_origin).normalized() + Vector3.UP * 0.20
		shards.direction = (pose.basis.inverse() * spray).normalized()
	shards.spread = 58.0 if blast else 82.0
	shards.initial_velocity_min = 1.6 if blast else 0.8
	shards.initial_velocity_max = 5.8 if blast else 2.4
	shards.gravity = Vector3.DOWN * 10.0
	shards.angular_velocity_min = -250.0
	shards.angular_velocity_max = 250.0
	shards.scale_amount_min = 0.30
	shards.scale_amount_max = 1.45
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.73, 0.9, 0.88)
	material.metallic = 0.50
	material.roughness = 0.17
	var shard := PrismMesh.new()
	shard.size = Vector3(0.04, 0.085, 0.007)
	shard.material = material
	shards.mesh = shard
	parent.add_child(shards)
	shards.global_transform = pose
	shards.finished.connect(shards.queue_free)
	shards.emitting = true
