extends SceneTree
## Two terminals: -- --loose-host and -- --loose-client.

const PORT: int = 17945
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var host: bool = "--loose-host" in OS.get_cmdline_user_args()
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(world)
	current_scene = world
	await process_frame
	var error: Error = world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	_check(error == OK, "ENet starts")
	var cash := world.get_node("Props/MoneyDisplay/BanknoteSingle") as LooseCashPickup
	var connected_frames: int = 0
	var frames: int = 0
	var placed: bool = false
	var saw_cash: bool = false
	var final_verified: bool = false
	var guest_id: int = 0
	while frames < 600:
		frames += 1
		var guest: CharacterBody3D
		for actor: CharacterBody3D in world._peer_players.values():
			actor.set_physics_process(false)
			if actor.owner_peer_id != 1:
				guest = actor
		if guest != null:
			guest_id = guest.owner_peer_id
			connected_frames += 1
			if host:
				if not placed:
					guest.position = Vector3(5.7, 0, -4.6)
					placed = true
				if guest.pocket_cash > 0 and not saw_cash:
					saw_cash = true
					_check(guest.pocket_cash == cash.cash_amount and cash.collector_peer_id == guest_id,
						"Host credits exactly one collectible to its requesting peer")
					_check(not cash.interact(world.get_node("TestPlayer")), "A second actor cannot collect the same cash")
			else:
				var direction: Vector3 = cash.global_position - guest.camera.global_position
				var yaw: float = atan2(-direction.x, -direction.z)
				var pitch: float = atan2(direction.y, Vector2(direction.x, direction.z).length())
				world.submit_player_input(Vector2.ZERO, false, false, yaw, pitch)
				if connected_frames == 25 or connected_frames == 35:
					world.request_interaction(cash)
				if connected_frames > 55:
					_check(guest.pocket_cash == cash.cash_amount, "Guest observes the host's pocket total without duplicate credit")
					_check(not cash.visible and cash.collision_layer == 0, "Collected cash disappears on the guest")
					_check(guest.loot_carrier.held_loot == null and not guest._is_carrying,
						"Guest has no fake two-handed note carry")
					_check(not cash.interact(guest), "Client cannot grant pocket cash directly")
					final_verified = true
					break
		elif host and saw_cash and guest_id != 0:
			_check(cash.visible and cash.collector_peer_id == 0, "Disconnect returns unsecured cash to the source")
			final_verified = true
			break
		await create_timer(0.016).timeout
	_check(final_verified, "Loose cash host/guest flow completes")
	world.leave_session(false)
	current_scene = null
	cash = null
	world.queue_free()
	await process_frame
	await process_frame
	print("Loose cash %s network smoke: %s" % ["host" if host else "client", "PASS" if failures == 0 else "FAIL"])
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)
