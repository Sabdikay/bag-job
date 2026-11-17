extends SceneTree
## godot --headless --fixed-fps 60 --path . --script res://tests/bouncer_smoke.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(world)
	current_scene = world
	world.play_offline()
	var npc := world.get_node("Bouncer") as Node3D
	var authored := npc.global_transform
	var animator := npc.find_child("AnimationPlayer", true, false) as AnimationPlayer
	assert(animator != null and animator.is_playing(), "Bouncer has an active animation")
	assert(String(animator.current_animation).begins_with("Walk"), "Bouncer uses the imported walk")
	var hitboxes := npc.get_node("DamageHitboxes") as HumanoidHitboxController
	assert(hitboxes.get_skeleton().get_bone_count() == 55, "Bouncer humanoid rig imports")
	assert(hitboxes.get_hitbox_by_part("head") != null, "Bouncer has head hit detection")
	for frame: int in 240:
		await physics_frame
	assert(npc.global_position.distance_to(authored.origin) > 1.0, "Bouncer walks around the actual room")
	var head := hitboxes.get_hitbox_by_part("head")
	var center := head.global_position
	var shot := hitboxes.intersect_shot(center + Vector3(0, 0, 2), center - Vector3(0, 0, 2))
	assert(not shot.is_empty(), "Bouncer mesh is hittable")
	npc.apply_weapon_damage(1000, "head")
	for frame: int in 120:
		await physics_frame
	assert(npc.is_dead() and npc.get_node("Ragdoll").is_active(), "Bouncer uses shared death physics")
	assert(world.restart_round(), "Room restart succeeds with the new NPC")
	await physics_frame
	assert(not npc.is_dead() and npc.global_position.distance_to(authored.origin) < 0.05, "Restart revives and restores Bouncer")
	assert(animator.is_playing(), "Bouncer resumes animation after restart")
	print("Bouncer smoke: PASS")
	quit()
