extends SceneTree
## Run two processes: this script -- --packing-host, then -- --packing-client.
## Uses real ENet locally; it does not certify Steam or two-machine transport.

const PORT: int = 17943
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var host: bool = "--packing-host" in OS.get_cmdline_user_args()
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(world)
	current_scene = world
	await process_frame
	var error: Error = world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	_check(error == OK, "ENet test transport starts")
	var station := world.get_node("Props/CashPacking") as CashPackingStation
	var host_player := world.get_node("TestPlayer") as CharacterBody3D
	host_player.set_physics_process(false)
	host_player.position = Vector3(0, 0, 3)
	var frames: int = 0
	var connected_frames: int = 0
	var saw_checkpoint: bool = false
	var saw_cancel: bool = false
	var sent_pickup: bool = false
	var pickup_frame: int = 0
	var completion_wait: int = 0
	var operator_actor: CharacterBody3D
	while frames < 1100:
		frames += 1
		if sent_pickup:
			completion_wait += 1
			if completion_wait > 40:
				break
		for actor: CharacterBody3D in world._peer_players.values():
			actor.set_physics_process(false)
			if actor.owner_peer_id != 1:
				operator_actor = actor
		if is_instance_valid(operator_actor):
			connected_frames += 1
			if host:
				# Test placement is host-owned, exactly as an authored spawn would be.
				if connected_frames == 1:
					operator_actor.position = Vector3(-3.55, 0, -4.2)
				operator_actor._update_cash_packing(1.0 / 60.0)
				if station.sealed and operator_actor.loot_carrier.held_loot == station.get_node("Duffel"):
					_check(true, "Host validates guest pickup of the sealed duffel")
					break
			else:
				var held: bool = connected_frames <= 90 or connected_frames > 125
				var pitch: float = -atan2(0.4, 1.68)
				var yaw: float = 0.0
				if station.sealed:
					var bag := station.get_node("Duffel") as CarryableLoot
					var direction: Vector3 = bag.global_position - operator_actor.camera.global_position
					yaw = atan2(-direction.x, -direction.z)
					pitch = atan2(direction.y, Vector2(direction.x, direction.z).length())
					held = false
					if not sent_pickup:
						_check(saw_checkpoint, "Client observes host checkpoint progression")
						_check(saw_cancel, "Client observes checkpoint preserved after releasing E")
						_check(station.packed_batches == 4, "Client sees exactly four packed loads")
						_check(not station.work(operator_actor, 0.05), "Client cannot advance authoritative work directly")
						pickup_frame = connected_frames
						sent_pickup = true
				world.submit_player_input(Vector2.ZERO, false, false, yaw, pitch, Vector2.ZERO, false, held)
				if sent_pickup and connected_frames == pickup_frame + 10:
					world.request_interaction(station.get_node("Duffel"))
				if sent_pickup and connected_frames > pickup_frame + 35:
					break
				if station.packed_batches > 0:
					saw_checkpoint = true
				if connected_frames > 108 and connected_frames < 125 and station.operator_peer_id == 0 and station.packed_batches == 1 and station.stage_progress == 0.0:
					saw_cancel = true
		await create_timer(0.016).timeout
	_check(frames < 1100 and station.sealed, "Host and client complete the same packed bag")
	world.leave_session(false)
	current_scene = null
	operator_actor = null
	host_player = null
	station = null
	world.queue_free()
	await process_frame
	await process_frame
	print("Cash packing %s network smoke: %s" % ["host" if host else "client", "PASS" if failures == 0 else "FAIL"])
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)
