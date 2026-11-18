extends SceneTree
## Coordinated ENet pair: -- --burn-host / --burn-client (localhost port 17962).

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := "--burn-host" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	var world := current_scene as NetworkWorld
	_check((world.host_enet(17962) if host else world.join_enet("127.0.0.1", 17962)) == OK, "ENet starts")
	var settings := root.get_node("GameSettings")
	var original: int = settings.taunt_hands
	settings.taunt_hands = 3
	var started := false
	var next_tap := 0
	var sent := 0
	var observed_final := false
	var observed_exhale := false
	var finished := false
	var final_at := -1
	for frame: int in 1800:
		await physics_frame
		var guest: CharacterBody3D
		for player: CharacterBody3D in world._peer_players.values():
			if player.owner_peer_id != 1:
				guest = player
		if guest == null:
			continue
		var visual: SmokingVisual = guest._smoking_visual
		var now := Time.get_ticks_msec()
		observed_exhale = observed_exhale or visual.exhale_count > 0
		if not host:
			if not started:
				started = true
				guest._request_taunt()
				guest._request_taunt()
				sent = 1
				next_tap = now + 1800
			elif sent < 13 and now >= next_tap:
				guest._last_smoke_tap_ms = -1000
				guest._request_taunt()
				sent += 1
				next_tap = now + 750
		if visual.puffs_consumed == 7 and guest._smoke_state == SmokingVisual.OFF:
			observed_final = true
			_check(not visual._mouth.visible and not visual._view.visible, "Consumed joint disappears on this peer")
			if host and final_at < 0:
				_check(guest._smoking_session.puffs == 7, "Only host counts the guest's seven puffs")
				final_at = now
		if host and final_at >= 0 and now - final_at > 650:
			_check(world.restart_round(), "Host can restart after consumption")
		if world.round_generation > 0:
			_check(visual.puffs_consumed == 0 and guest._smoke_state == SmokingVisual.OFF, "Restart clears replicated consumption")
			finished = true
			await create_timer(0.7 if host else 0.2).timeout
			break
	_check(observed_final and observed_exhale and finished, "Burn-down, exhalation and restart reach both peers")
	settings.taunt_hands = original
	world.leave_session(false)
	print("Smoking burn %s network: %s" % ["host" if host else "client", "PASS" if _failures == 0 else "FAIL"])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
