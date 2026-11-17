class_name AuirelGlassShards
extends RefCounted

const BREAK_SOUND := preload("res://assets/audio/glass/glass_break.mp3")


static func burst(parent: Node3D, volume: CollisionShape3D, amount: int) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.name = "GlassBreakSound"
	sound.stream = BREAK_SOUND
	sound.bus = &"SFX"
	sound.volume_db = -4.0
	sound.unit_size = 7.0
	sound.max_distance = 35.0
	sound.position = volume.position
	parent.add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()
	var shards := CPUParticles3D.new()
	shards.amount = amount
	shards.lifetime = 0.65
	shards.one_shot = true
	shards.explosiveness = 1.0
	shards.emitting = false
	shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shards.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var glass_box := volume.shape as BoxShape3D
	shards.emission_box_extents = glass_box.size * 0.46
	shards.position = volume.position
	shards.direction = Vector3.UP
	shards.spread = 82.0
	shards.initial_velocity_min = 0.8
	shards.initial_velocity_max = 2.4
	shards.angular_velocity_min = -250.0
	shards.angular_velocity_max = 250.0
	shards.scale_amount_min = 0.55
	shards.scale_amount_max = 1.45
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.64, 0.9, 0.86)
	material.metallic = 0.35
	material.roughness = 0.2
	var shard := PrismMesh.new()
	shard.size = Vector3(0.04, 0.085, 0.007)
	shard.material = material
	shards.mesh = shard
	parent.add_child(shards)
	shards.finished.connect(shards.queue_free)
	shards.emitting = true
