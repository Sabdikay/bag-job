extends SceneTree
## Integration test for Night Zombie Mode: starter Glock + flashlight toggle (V),
## zombie spawning & AI, 200 headshot kills + ragdoll, barricade breach/repair, armory crate,
## bio barrel explosion, wave progression, death overlay, and clean restart.

const GLOCK_FLASH_MOD := HK416Model.Module.FLASHLIGHT

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: " + message)
	else:
		_failures += 1
		push_error("FAIL: " + message)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _physics_frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _run() -> void:
	change_scene_to_file("res://scenes/levels/zombie_night.tscn")
	await scene_changed
	await _frames(4)

	var level := current_scene as ZombieModeController
	_check(level != null, "Zombie Night level loads cleanly")
	if level == null:
		quit(1)
		return

	var player := level.get_node(^"TestPlayer") as CharacterBody3D
	var start_fov: float = player.camera.fov
	_check(player.owns_weapon(PistolWeapon.Kind.GLOCK) and player._pistol is GlockWeapon,
		"Player starts Zombie Night armed with Glock 19")
	_check((player._pistol.get_module_mask() & GLOCK_FLASH_MOD) != 0,
		"Starter Glock has underbarrel flashlight installed")
	var gun_light := player._pistol.get_node(^"Recoil/InspectionMounts/Side/UnderbarrelFlashlight/Light") as SpotLight3D
	_check(gun_light.is_visible_in_tree(), "Glock flashlight projects on spawn in Zombie Mode")
	_check(is_equal_approx(start_fov, 80.0), "Zombie Mode keeps vanilla BAG JOB shooting FOV intact")

	# Test V keybind / toggle_flashlight on weapon flashlight and unarmed shoulder fallback.
	var v_key := InputEventKey.new()
	v_key.physical_keycode = KEY_V
	v_key.pressed = true
	_check(InputMap.event_is_action(v_key, &"toggle_flashlight"), "V key is bound to toggle_flashlight")
	var toggle_ev := InputEventAction.new()
	toggle_ev.action = &"toggle_flashlight"
	toggle_ev.pressed = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var captures_mouse := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if captures_mouse:
		player._unhandled_input(toggle_ev)
	else:
		player.toggle_flashlight()
	await _frames(2)
	_check(not player.flashlight_on and not gun_light.is_visible_in_tree(),
		"Pressing toggle_flashlight (V) turns off Glock flashlight")
	if captures_mouse:
		player._unhandled_input(toggle_ev)
	else:
		player.toggle_flashlight()
	await _frames(2)
	_check(player.flashlight_on and gun_light.is_visible_in_tree(),
		"Pressing toggle_flashlight (V) turns Glock flashlight back on")

	player.server_select_quick_slot(player.QuickSlot.HANDS)
	await create_timer(0.30).timeout
	await _frames(2)
	_check(player._shoulder_flashlight != null and player._shoulder_flashlight.is_visible_in_tree(),
		"Unarmed in Zombie Mode activates shoulder backup flashlight")
	player.server_select_quick_slot(player.QuickSlot.SIDEARM)
	await create_timer(0.35).timeout
	await _frames(2)
	_check(not player._shoulder_flashlight.is_visible_in_tree() and gun_light.is_visible_in_tree(),
		"Switching back to Glock hands restores weapon light without double cones")

	# Wave 1 spawns Walkers/Runners, navigation routes cleanly, Brute equips helmet & armor.
	player.set_physics_process(false)
	level.start_next_wave()
	await _physics_frames(25)
	_check(level.current_wave == 1 and level.get_node(^"Zombies").get_child_count() >= 1,
		"Wave 1 starts and spawns zombies")

	var features: PackedStringArray = PackedStringArray(ProjectSettings.get_setting("application/config/features", PackedStringArray()))
	_check(features.has("4.7") and not features.has("4.8"),
		"Project configuration remains pinned to Godot 4.7 without 4.8 upgrade")

	var walker := level.spawn_zombie(ZombieController.Archetype.WALKER, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, -4.5)))
	var brute := level.spawn_zombie(ZombieController.Archetype.BRUTE, Transform3D(Basis.IDENTITY, Vector3(3.2, 0.05, -4.5)))
	await _frames(3)
	_check(ZombieVisual._merged_archetype_cache.size() == 3
		and walker.persona.find_child("ZombieBody", true, false) != null
		and walker.persona.find_child("ZombieShadowMesh", true, false) != null,
		"Prewarm caches all 3 merged zombie archetypes with single ZombieBody + ZombieShadowMesh")
	var merged_cache_count := ZombieVisual._merged_archetype_cache.size()
	var mesh_profile_count := HumanoidMeshProfile._cache.size()
	var extra_runner := level.spawn_zombie(ZombieController.Archetype.RUNNER, Transform3D(Basis.IDENTITY, Vector3(-2.5, 0.05, -4.5)))
	var extra_brute := level.spawn_zombie(ZombieController.Archetype.BRUTE, Transform3D(Basis.IDENTITY, Vector3(4.5, 0.05, -4.5)))
	await _frames(2)
	_check(ZombieVisual._merged_archetype_cache.size() == merged_cache_count
		and HumanoidMeshProfile._cache.size() == mesh_profile_count,
		"Spawning additional zombie archetypes reuses prewarmed visual & hitbox caches cleanly")
	extra_runner.queue_free()
	extra_brute.queue_free()
	_check(ZombieController.GROAN_STREAMS.size() == 5 and ZombieController.ATTACK_STREAMS.size() == 3
		and ZombieController.DEATH_STREAMS.size() == 3 and player.ZOMBIE_HIT_STREAMS.size() == 3
		and walker._impact_audio != null and walker._step_audio != null,
		"Zombie and player-hit CC0 audio pools are loaded and attached")
	_check(brute.persona.find_child("RiotHelmet", true, false) != null and brute.persona.get_node_or_null(^"Armor") != null,
		"Zombie Brute equips custom RiotHelmet and CombatArmor")
	_check(walker.persona.find_child("ZombieBodyPose", true, false) != null,
		"Zombie rigs attach ZombieBodyPose modifier")
	var walker_tris := 0
	for n: Node in walker.persona.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi != null and mi.visible and mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				walker_tris += int(RenderingServer.mesh_get_surface(mi.mesh.get_rid(), s).get("index_count", 0)) / 3
	var eye_motion := walker.persona.find_child("EyeMotion", true, false) as SkeletonModifier3D
	_check(walker_tris > 1000 and walker_tris < 18000 and eye_motion != null and not eye_motion.active,
		"Zombie meshes are compacted under 18k tris and EyeMotion modifier is disabled (got %d)" % walker_tris)

	# Headshot kills Walker (110 HP vs 200 headshot) and awards cash without holstering Glock.
	var cash_before: int = player.pocket_cash
	var kills_before: int = level.kills
	var walker_hb := walker.persona.get_node(^"DamageHitboxes/Head") as DamageHitbox
	walker_hb.register_hit()
	walker.apply_weapon_damage(PistolWeapon.DAMAGE_RULES.head_damage, "head")
	await _frames(3)
	var walker_hb_ctrl := walker.persona.get_node(^"DamageHitboxes") as HumanoidHitboxController
	_check(not walker_hb_ctrl.active and (walker._animator == null or not walker._animator.active),
		"Dead zombie disables DamageHitboxes and AnimationPlayer updates")
	_check(walker._impact_audio.stream == ZombieController.HEADSHOT_STREAM,
		"Headshot hitbox plays dedicated bone-crunch impact SFX")
	_check(walker.is_dead() and walker.persona.get_node(^"Ragdoll").is_active(),
		"Headshot instantly kills Walker and activates HumanoidRagdoll")
	_check(level.kills == kills_before + 1 and level.headshots >= 1 and player.pocket_cash > cash_before
		and player._cash_reach_time <= 0.0 and player._is_pistol_drawn(),
		"Zombie kill awards cash without interrupting drawn Glock")

	# Live zombie attacks an intact barricade and a nearby player.
	var barricade := level.get_node(^"Barricades/BarricadeNorth") as ZombieBarricade
	var sieger := level.spawn_zombie(ZombieController.Archetype.RUNNER, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, -11.4)))
	await _physics_frames(55)
	_check(barricade.hp < ZombieBarricade.MAX_HP, "Live Runner autonomously attacks blocking barricade")
	sieger.queue_free()

	barricade.apply_zombie_hit(120.0)
	_check(barricade.is_breached() and barricade.intact_planks() == 0,
		"Barricade loses planks and breaches at 0 HP")
	var cash_rep: int = player.pocket_cash
	_check(barricade.interact(player) and not barricade.is_breached() and barricade.intact_planks() == 1
		and player.pocket_cash == cash_rep + ZombieBarricade.REPAIR_REWARD,
		"Repairing barricade restores planks, collision, and grants repair cash")

	var biter := level.spawn_zombie(ZombieController.Archetype.RUNNER, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 1.35)))
	var hp_pre_bite: float = player._health
	await _physics_frames(55)
	_check(player._health < hp_pre_bite, "Live zombie damages nearby player in melee range")
	_check(player._melee_hit_audio != null and player._melee_hit_audio.stream in player.ZOMBIE_HIT_STREAMS,
		"Zombie melee hit plays dedicated CC0 player-hit impact sound")
	_check(player._damage_hitboxes._wound_pool.is_empty(),
		"Zombie melee hits do not allocate player ImmediateMesh wound pools")
	biter.queue_free()
	player.restore_health(player.maximum_health)

	# Armory Crate sells shotgun, medkit, and ammo refill.
	player.pocket_cash = 1000
	var crate := level.get_node(^"ArmoryCrate") as ZombieArmoryCrate
	var buy_msg := crate.buy_shop_item(player, ZombieArmoryCrate.ItemId.REMINGTON_870)
	_check(player.owns_weapon(PistolWeapon.Kind.REMINGTON_870) and player.pocket_cash == 740,
		"Armory Crate sells Remington 870 cleanly (%s)" % buy_msg)
	player.server_select_quick_slot(player.QuickSlot.RIFLE)
	await create_timer(0.45).timeout
	await _frames(2)
	_check(player._pistol is Remington870Weapon, "Player equips purchased Remington 870 into primary slot")
	var shot_target := level.spawn_zombie(ZombieController.Archetype.BRUTE, Transform3D(Basis.IDENTITY, player.global_position + Vector3(0.0, 0.0, -2.5)))
	await _frames(2)
	var pre_shot_hp: float = shot_target.get_health()
	player.camera.look_at(shot_target.global_position + Vector3.UP * 1.15, Vector3.UP)
	player._pistol.pull_trigger()
	await _frames(4)
	_check(shot_target.get_health() < pre_shot_hp, "Remington 870 shot hits compacted Brute hitbox mesh via intersect_shot")
	shot_target.queue_free()
	player.apply_weapon_damage(50.0, "upper_torso")
	var hp_damaged: float = player._health
	crate.buy_shop_item(player, ZombieArmoryCrate.ItemId.MEDKIT)
	_check(player._health > hp_damaged and is_equal_approx(player._health, player.maximum_health),
		"Medkit heals player without death pulse")

	# BioBarrel detonates on bullet hits and kills nearby zombie.
	var barrel := level.get_node(^"BioBarrels/BarrelNW") as ZombieBioBarrel
	var near_walker := level.spawn_zombie(ZombieController.Archetype.WALKER, Transform3D(Basis.IDENTITY, barrel.global_position + Vector3(1.2, 0.05, 0.0)))
	await _frames(2)
	barrel.on_bullet_hit(barrel.global_position, Vector3.FORWARD)
	barrel.on_bullet_hit(barrel.global_position, Vector3.FORWARD)
	await _frames(3)
	_check(near_walker.is_dead(), "Exploding BioBarrel kills adjacent zombie")
	var barrels_root := level.get_node(^"BioBarrels")
	var bursts_before := 0
	for child: Node in barrels_root.get_children():
		if child is GrenadeBurst:
			bursts_before += 1
	level._respawn_missing_barrels()
	await _frames(2)
	var bursts_after := 0
	for child: Node in barrels_root.get_children():
		if child is GrenadeBurst:
			bursts_after += 1
	_check(not barrel._exploded and is_equal_approx(barrel.hp, ZombieBioBarrel.MAX_HP)
		and bursts_before >= 1 and bursts_after == bursts_before,
		"Respawning bio barrels resets exploded barrels in-place without freeing active GrenadeBurst VFX")

	# Death shows SIGNAL LOST overlay & SettingsMenu can cleanly restart Zombie Night.
	player.apply_weapon_damage(500.0, "upper_torso")
	await _frames(2)
	_check(player._is_dead and level.phase == ZombieModeController.Phase.GAME_OVER
		and level.hud._game_over_panel.visible,
		"Player death enters GAME_OVER and reveals SIGNAL LOST UI")

	var settings := root.get_node(^"SettingsMenu")
	_check(settings._can_restart_zombie(level), "SettingsMenu recognizes Zombie Night restartability")
	settings._on_restart_pressed()
	settings._on_restart_confirmed()
	await scene_changed
	await process_frame
	var restarted := current_scene as ZombieModeController
	var rp := restarted.get_node(^"TestPlayer") as CharacterBody3D
	_check(restarted != null and restarted != level and restarted.current_wave == 0
		and rp.owns_weapon(PistolWeapon.Kind.GLOCK)
		and (rp._pistol.get_module_mask() & GLOCK_FLASH_MOD) != 0,
		"Restarting Zombie Night reloads arena cleanly with fresh wave & flashlight Glock")

	# Clearing a wave enters extended buy break (>= 20s, configured 25s).
	restarted.start_next_wave()
	restarted._spawn_queue.clear()
	for z: Node in restarted._alive_zombies.duplicate():
		(z as ZombieController).apply_weapon_damage(9999.0, "head")
	await _frames(3)
	_check(restarted.phase == ZombieModeController.Phase.BREAK and restarted._phase_timer >= 20.0,
		"Clearing wave grants extended buy break timer (>= 20s)")

	# Traveling back to Test Room exposes Zombie Mode entry cleanly without leaking inventory.
	settings.travel_between_levels()
	await scene_changed
	await process_frame
	await process_frame
	var room := current_scene as NetworkWorld
	_check(room != null and not room.get_node(^"TestPlayer").owns_weapon(PistolWeapon.Kind.REMINGTON_870),
		"Returning from Zombie Night restores Test Room without leaking Zombie Crate weapons")
	var lobby := room.get_node(^"ConnectionMenu") as ConnectionMenu
	_check(lobby != null and lobby._zombie_mode != null and lobby._zombie_mode.visible,
		"ConnectionMenu displays Zombie Mode entry button")
	settings.open_zombie_mode()
	await scene_changed
	await _frames(4)
	var entered := current_scene as ZombieModeController
	_check(entered != null and entered.get_node(^"TestPlayer").owns_weapon(PistolWeapon.Kind.GLOCK)
		and int(entered.get_node(^"TestPlayer").pocket_cash) == ZombieModeController.STARTING_CASH,
		"SettingsMenu.open_zombie_mode launches Zombie Night with starter Glock & cash")

	entered.queue_free()
	await _frames(2)
	print("Zombie mode smoke: %s" % ("PASS" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)
