extends SceneTree
## Two terminals: this script -- --restart-host / --restart-client.

const PORT: int = 17944
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var host: bool = "--restart-host" in OS.get_cmdline_user_args()
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(world)
	current_scene = world
	await process_frame
	if not host:
		# Simulate joining after a previous session with a larger round counter.
		world.round_generation = 99
	var error: Error = world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	_check(error == OK, "ENet starts")
	var frames: int = 0
	var phase_frames: int = 0
	var placed: bool = false
	var saw_packing: bool = false
	var sent_stale: bool = false
	var final_verified: bool = false
	var peer_id: int = 0
	var observed_generation: int = 0
	var transport: MultiplayerPeer = world.multiplayer.multiplayer_peer
	while frames < 900:
		frames += 1
		var guest: CharacterBody3D
		for actor: CharacterBody3D in world._peer_players.values():
			actor.set_physics_process(false)
			if actor.owner_peer_id != 1:
				guest = actor
		if guest != null:
			peer_id = guest.owner_peer_id
			var cash := world.get_node("Props/CashPacking") as CashPackingStation
			if world.round_generation != observed_generation:
				observed_generation = world.round_generation
				phase_frames = 0
			phase_frames += 1
			if cash.stage_progress > 0.1:
				saw_packing = true
			if host:
				if not placed:
					guest.position = Vector3(-3.55, 0, -4.2)
					placed = true
				guest._update_cash_packing(1.0 / 60.0)
				if world.round_generation == 0 and cash.packed_batches >= 1 and not world._restart_pending:
					_check(world.restart_round(), "Host starts a shared restart during guest packing")
				elif world.round_generation == 1 and phase_frames == 65:
					_check(guest._server_movement == Vector2.ZERO and not guest._server_interacting,
						"Delayed input from the old generation is rejected")
					_check(cash.packed_batches == 0 and cash.operator_peer_id == 0, "Packing assignments are cleared")
					_check(world.restart_round(), "Host can restart the same live session again")
				elif world.round_generation == 2 and phase_frames > 65:
					_check(world._peer_players.has(peer_id), "Guest identity survives repeated restart")
					_check(world.multiplayer.multiplayer_peer == transport, "Restart preserves the live transport")
					final_verified = true
					break
			else:
				if world.round_generation == 0:
					world.submit_player_input(Vector2.ZERO, false, false, 0, -atan2(0.4, 1.68), Vector2.ZERO, false, true)
				elif world.round_generation == 1 and not sent_stale:
					_check(saw_packing, "Guest saw packing before the restart")
					_check(not world.restart_round(), "Guest cannot restart the shared room")
					root.get_node("SettingsMenu").open_settings()
					_check(root.get_node("SettingsMenu").get_node("%RestartRoundButton").disabled,
						"Guest restart button is disabled")
					root.get_node("SettingsMenu").close_settings()
					world._submit_player_input.rpc_id(1, Vector2.ONE, true, true, 1.5, 0.5, Vector2.ZERO, true, true, 0)
					sent_stale = true
				elif world.round_generation == 2 and phase_frames > 15:
					_check(cash.packed_batches == 0 and not cash.sealed, "Guest sees fresh cash after both restarts")
					_check(guest.global_position.distance_to(world._spawn_transform(world._spawn_index_for(peer_id)).origin) < 0.2,
						"Guest sees its restored spawn")
					final_verified = true
					# Leave enough time for the host's final assertions.
					_check(world.multiplayer.multiplayer_peer == transport, "Restart preserves the live transport")
					await create_timer(1.7).timeout
					break
		await create_timer(0.016).timeout
	_check(final_verified and world.round_generation == 2, "Both peers observe two completed restarts")
	world.leave_session(false)
	current_scene = null
	world.queue_free()
	await process_frame
	await process_frame
	print("Round restart %s network smoke: %s" % ["host" if host else "client", "PASS" if failures == 0 else "FAIL"])
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)
