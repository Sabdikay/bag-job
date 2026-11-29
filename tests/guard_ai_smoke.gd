extends SceneTree
var failures: int = 0
func _init() -> void:
	call_deferred("_run")
func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
	else:
		print("PASS: ", message)
func _run() -> void:
	var scene := load("res://scenes/guard_combat_lab.tscn") as PackedScene
	var lab := scene.instantiate()
	root.add_child(lab)
	current_scene = lab
	for frame in 30:
		if lab.guards.size() == 2:
			break
		await physics_frame
	check(lab.guards.size() == 2, "Two existing guard skins spawn")
	if lab.guards.size() != 2:
		quit(1)
		return
	for guard: CharacterBody3D in lab.guards:
		check(guard.persona.get_node(^"Armor") is CombatArmor, "Standalone lab guard retains its test vest")
	# Keep the target alive across the independent perception and stance checks.
	# Only the guard under test should be able to affect the damage assertion.
	for audio: Node in lab.find_children("*", "AudioStreamPlayer3D", true, false):
		(audio as AudioStreamPlayer3D).stream = null
	lab.player._health = 10000.0
	lab.guards[1].set_physics_process(false)
	lab.guards[0]._rng.seed = 1911
	for frame in range(120):
		await physics_frame
	var guard: CharacterBody3D = lab.guards[0]
	var player: CharacterBody3D = lab.player
	var initial_guard_position := guard.global_position
	player.set_physics_process(false)
	player.global_position = Vector3(50, 0, 50)
	guard.state = guard.State.PATROL
	guard.set("_memory", 0.0)
	guard.set("_visible", false)
	for frame in range(90):
		await physics_frame
	check(guard.global_position.distance_to(initial_guard_position) > 0.3, "Guard physically follows patrol path")
	print("PATROL DEBUG ", initial_guard_position, " -> ", guard.global_position, " velocity ", guard.velocity, " target ", guard.agent.target_position, " state ", guard.state)
	print("PATH ", guard.agent.get_current_navigation_path(), " NEXT ", guard.agent.get_next_path_position(), " FINISHED ", guard.agent.is_navigation_finished())
	player.set_physics_process(false)
	player.global_position = Vector3(-8, 0.05, -3)
	guard.global_position = Vector3(-8, 0.05, -7)
	guard.rotation = Vector3.ZERO
	await physics_frame
	check(guard.can_see_target(), "Visible target detected")
	var cloud := GrenadeBurst.new()
	cloud.kind = GrenadeModel.Kind.SMOKE
	cloud.position = Vector3(-8, 0, -5)
	lab.add_child(cloud)
	cloud._age = 2.0
	check(not guard.can_see_target(), "Combat guard cannot see through grenade smoke")
	cloud.free()
	guard.persona.apply_grenade_flash(1.0)
	check(not guard.can_see_target(), "Flash temporarily blocks combat guard vision")
	guard.persona._flash_remaining = 0.0
	guard.rotation.y = PI
	check(not guard.can_see_target(), "Rear target outside FOV")
	guard.rotation = Vector3.ZERO
	guard.global_position = Vector3(0, 0.05, -4)
	player.global_position = Vector3(0, 0.05, 4)
	await physics_frame
	check(not guard.can_see_target(), "Solid cover blocks vision")
	guard.hear_noise(player.global_position, 24.0)
	check(guard.state == guard.State.INVESTIGATE, "Nearby sound triggers investigation")
	var original_weapon := player._pistol as PistolWeapon
	var hk := preload("res://scenes/objects/hk416_weapon.tscn").instantiate() as HK416Weapon
	player.equip_pistol(hk)
	hk.shot_audio.stream = null
	var player_position := player.global_position
	player.global_position = guard.global_position + Vector3.BACK * 12.0
	var shot := Transform3D(Basis.looking_at(Vector3.UP, Vector3.RIGHT), player.global_position + Vector3.UP * 1.5)
	guard.state = guard.State.PATROL
	guard.suspicion = 0.0
	player.server_set_weapon_module(HK416Model.Module.SUPPRESSOR, true)
	hk._on_fired(shot)
	check(guard.state == guard.State.PATROL, "A distant suppressed shot stays outside guard hearing")
	player.server_set_weapon_module(HK416Model.Module.SUPPRESSOR, false)
	hk._on_fired(shot)
	check(guard.state == guard.State.INVESTIGATE, "The same guard hears the stock muzzle")
	player.global_position = guard.global_position + Vector3.BACK * 27.0
	shot.origin = player.global_position + Vector3.UP * 1.5
	guard.state = guard.State.PATROL
	hk._on_fired(shot)
	check(guard.state == guard.State.PATROL, "The stock shot stays outside hearing at the longer distance")
	player.server_set_weapon_module(HK416Model.Module.MUZZLE_BRAKE, true)
	hk._on_fired(shot)
	check(guard.state == guard.State.INVESTIGATE, "The muzzle brake draws attention from farther away")
	player._draw_weapon(original_weapon)
	player.global_position = player_position
	guard.suspicion = 1.0
	guard.state = guard.State.COMBAT
	var previous_health := float(player.get("_health"))
	guard.call("_fire", Transform3D(Basis.IDENTITY, Vector3(0, 1.2, -4)))
	check(float(player.get("_health")) == previous_health, "Wall blocks ballistic damage")
	var path := NavigationServer3D.map_get_path(guard.agent.get_navigation_map(), Vector3(0, 0, -4), Vector3(0, 0, 4), true)
	check(path.size() > 2, "Navigation routes around central wall")
	guard.global_position = Vector3(-8, 0.05, -7)
	player.global_position = Vector3(-8, 0.05, -3)
	# Continue after the first hit so a later fatal hit cannot holster the test weapon.
	for frame in range(720):
		await physics_frame
		if player._health < previous_health:
			break
	check(guard.shots_fired > 0, "Guard fires at confirmed target")
	check(player._health < previous_health, "Shots damage player")
	guard.state = guard.State.COMBAT
	guard.set("_visible", true)
	guard.last_known = player.global_position
	guard.set("_stance_time", 0.0)
	guard.set("_scan", 1.0)
	guard.set("_cover_target", Vector3.INF)
	guard.set("_cover_timer", 1.0)
	guard.velocity = Vector3.ZERO
	# Test stance in a confirmed clear lane, not at a cover position chosen
	# during the preceding twelve seconds of autonomous combat.
	guard.global_position = Vector3(-8, 0.05, -7)
	player.global_position = Vector3(-8, 0.05, -3)
	guard.gun.global_position = guard.global_position + Vector3.UP * 1.3
	await physics_frame
	await physics_frame
	check(guard.is_crouching, "Guard adopts combat crouch")
	var controller := guard.persona.get_node("DamageHitboxes") as HumanoidHitboxController
	var head := controller.get_hitbox_by_part("head")
	var skeleton := controller.get_skeleton()
	var head_pose := skeleton.global_transform * skeleton.get_bone_global_pose(head.bone_index)
	var shape := head.get_node("Shape") as CollisionShape3D
	var head_position := head_pose * shape.transform * shape.shape.get_debug_mesh().get_aabb().get_center()
	var weapon := player.get("_pistol") as PistolWeapon
	# The rig's bone pivot can fall behind the forearm in the crouched aim pose.
	for side: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
		var origin := head_position + side * 0.65
		var surface := controller.intersect_shot(origin, head_position - side * 0.1)
		if surface.get("collider") == head:
			weapon.call("_on_fired", Transform3D(Basis.looking_at(-side), origin))
			break
	check(bool(guard.persona.call("is_dead")), "Player weapon ray kills guard through movement capsule")
	for frame in range(10):
		await physics_frame
	check(guard.state == guard.State.DEAD, "Fatal damage disables AI")
	print("Guard AI failures: ", failures)
	lab.queue_free()
	for frame in range(5):
		await process_frame
	quit(1 if failures else 0)
