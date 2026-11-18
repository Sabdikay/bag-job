extends SceneTree
## Two processes: -- --smoke-host and --smoke-client (localhost ENet).

const PORT := 17947
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := "--smoke-host" in OS.get_cmdline_user_args()
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(world)
	current_scene = world
	await process_frame
	_check((world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)) == OK, "ENet starts")
	var settings := root.get_node("GameSettings")
	var original: int = settings.taunt_hands
	var sent := false
	var restarted := false
	var finished := false
	var restart_ticks := 0
	var smoke_seen_ms: int = -1
	var local_effect_seen := false
	for frame: int in 500:
		var guest: CharacterBody3D
		for actor: CharacterBody3D in world._peer_players.values():
			if actor.owner_peer_id != 1:
				guest = actor
		if guest != null:
			if not host and guest._joint_effect.level > 0.0:
				local_effect_seen = true
			if not host and not sent:
				settings.taunt_hands = 3
				guest._request_taunt()
				guest._request_taunt()
				sent = true
			elif host and guest._smoke_state == SmokingVisual.PINNED and not restarted:
				if smoke_seen_ms < 0:
					smoke_seen_ms = Time.get_ticks_msec()
				if Time.get_ticks_msec() - smoke_seen_ms < 1800:
					await create_timer(0.016).timeout
					continue
				_check(world.get_node("TestPlayer")._joint_effect.level == 0.0, "Guest smoking does not intoxicate the host view")
				_check(guest._smoking_visual._mouth.visible, "Host sees guest's pinned joint")
				_check(guest._smoking_visual._mouth.smoke.emitting, "Host sees smoke emission on the guest model")
				_check(guest._smoking_session.puffs == 1 and guest._smoking_visual.puffs_consumed == 1, "Host consumes one puff for the guest's double tap")
				_check(guest._smoking_visual.exhale_count > 0, "Host sees the guest exhale after drawing")
				_check(world.restart_round(), "Host restarts the shared room")
				restarted = true
			elif world.round_generation == 1:
				restart_ticks += 1
				if restart_ticks == 1:
					_check(guest._smoke_state == SmokingVisual.OFF, "Restart clears guest smoke on both peers")
					_check(guest._joint_effect.level == 0.0, "Restart clears joint effect on both peers")
				finished = true
				if host:
					# Let the guest receive and acknowledge the reliable restart.
					await create_timer(1.0).timeout
				else:
					await create_timer(0.5).timeout
				break
		await create_timer(0.016).timeout
	_check(finished, "Smoking network scenario completes")
	if not host:
		_check(local_effect_seen, "Guest sees the joint effect on their own view")
	settings.taunt_hands = original
	world.leave_session(false)
	world.queue_free()
	await process_frame
	print("Smoking %s network smoke: %s" % ["host" if host else "client", "PASS" if failures == 0 else "FAIL"])
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)
