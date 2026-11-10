extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(world)
	current_scene = world
	await process_frame
	await process_frame
	_check(world.get_node("ConnectionMenu").visible, "Regression starts with the connection overlay still open")
	_check(world.can_restart_round(), "Offline restart is available even when Steam/menu overlay remains open")
	var actor := world.get_node("TestPlayer") as CharacterBody3D
	actor.set_physics_process(false)
	var settings := root.get_node("SettingsMenu")
	var volume: float = root.get_node("GameSettings").master_volume
	var peer: MultiplayerPeer = world.multiplayer.multiplayer_peer
	settings.open_settings()
	settings._on_restart_pressed()
	_check(settings.get_node("RestartConfirmation").visible, "Restart requires confirmation in the settings menu")
	settings.get_node("RestartConfirmation").hide()
	_check(world.round_generation == 0, "Cancelling confirmation keeps the round intact")
	settings.close_settings()
	var children: int = world.get_child_count()
	for cycle: int in range(5):
		var props: Node = world.get_node("Props")
		var station := props.get_node("CashPacking") as CashPackingStation
		station.packed_batches = 4
		station.sealed = true
		await physics_frame
		await physics_frame
		actor.position = Vector3(-2.62, 0, -4.2)
		var held_bag := station.get_node("Duffel") as CarryableLoot
		actor.camera.look_at(held_bag.global_position)
		_check(actor.loot_carrier.try_interact(held_bag), "Duffel can be held before restart")
		var safe := props.get_node("Safe") as OpenableSafe
		safe.position.x += 3.0
		safe.opening_time = safe._clip_length
		var loot := props.get_node("MoneyBag") as CarryableLoot
		loot.position = Vector3(4, 3, 3)
		var stand := world.get_node("Props/PistolStand") as PistolPickup
		_check(stand.interact(actor), "Weapon can be equipped before restart %d" % cycle)
		actor.position = Vector3(3, 0, 2)
		actor.set_server_input(Vector2.ONE, true, true, 1.0, 0.5, Vector2.ZERO, true, true)
		actor._set_crouching(true)
		actor.apply_weapon_damage(1000.0, "head")
		var generation: int = world.round_generation
		_check(world.restart_round(), "Host can restart cycle %d" % cycle)
		_check(not world.restart_round(), "Duplicate click cannot queue another restart")
		await process_frame
		await physics_frame
		await process_frame
		_check(world.round_generation == generation + 1, "Exactly one generation is started")
		_check(world.multiplayer.multiplayer_peer == peer, "Restart preserves the session transport")
		_check(world.get_child_count() == children, "Repeated restart does not accumulate world nodes")
		var fresh := world.get_node("Props/CashPacking") as CashPackingStation
		_check(not fresh.sealed and fresh.packed_batches == 0 and fresh.stage_progress == 0.0, "Cash is unfilled again")
		_check((fresh.get_node("Duffel") as RigidBody3D).freeze, "Empty duffel is locked again")
		var new_safe := world.get_node("Props/Safe") as OpenableSafe
		_check(new_safe.opening_time == 0.0 and absf(new_safe.position.x) < 0.01, "Safe is closed at its authored position")
		_check(not new_safe.is_being_carried(), "Safe handle assignments are empty")
		_check(not actor._is_dead and actor._health == actor.maximum_health and not actor._collision_shape().disabled, "Player revives with movement collision")
		_check(not actor.is_crouching and actor._server_movement == Vector2.ZERO and not actor._server_interacting, "Crouch and held input are cleared")
		_check(actor.loot_carrier.held_loot == null and not actor._is_carrying, "Restart clears carried loot and grip state")
		_check(actor._pistol == null and not world.get_node("Props/PistolStand").taken, "Weapon is returned to the fresh stand")
		_check(actor.global_position.distance_to(world._spawn_transform(0).origin) < 0.01, "Player returns to the assigned spawn")
		_check(root.get_node("GameSettings").master_volume == volume, "Personal settings survive restart")
		actor.position = Vector3(-3.55, 0, -4.2)
		for tick: int in range(15):
			actor.set_server_input(Vector2.ZERO, false, false, 0.0, -atan2(0.4, 1.68), Vector2.ZERO, false, true)
			actor._update_cash_packing(1.0 / 60.0)
			await physics_frame
		_check(fresh.stage_progress > 0.1, "Fresh cash can actually be packed again")
	# Exercise the actual accepted UI path after the repeated direct checks.
	world.get_node("ConnectionMenu").visible = true
	settings.open_settings()
	_check(not settings.get_node("%RestartRoundButton").disabled, "Connection overlay cannot disable the offline restart button")
	settings._on_restart_pressed()
	settings._on_restart_confirmed()
	await process_frame
	await process_frame
	_check(world.round_generation == 6 and not settings.visible, "Confirm restarts and returns to gameplay")
	_check(not world.get_node("ConnectionMenu").visible, "Offline restart also closes the stale connection overlay")
	current_scene = null
	actor = null
	world.queue_free()
	await process_frame
	await process_frame
	print("Round restart smoke: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)
