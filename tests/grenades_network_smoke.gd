extends SceneTree
## Run in two processes with -- --grenade-host and -- --grenade-client.

const PORT := 17956


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := "--grenade-host" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var world := current_scene as NetworkWorld
	var result := world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	if result != OK:
		quit(1)
		return
	var stage := 0
	var saw_pin := false
	var saw_primed := false
	var saw_windup := false
	var saw_release := false
	var heard_pin := false
	var heard_lever := false
	var deadline := Time.get_ticks_msec() + 18000
	while Time.get_ticks_msec() < deadline:
		var guest: CharacterBody3D
		for actor: CharacterBody3D in world._peer_players.values():
			if actor.owner_peer_id != 1:
				guest = actor
		if guest != null:
			saw_pin = saw_pin or guest.grenade_throw_phase == guest.GrenadeThrow.PULLING_PIN
			saw_primed = saw_primed or guest.grenade_throw_phase == guest.GrenadeThrow.PRIMED
			saw_windup = saw_windup or guest.grenade_throw_phase == guest.GrenadeThrow.WINDUP
			saw_release = saw_release or guest.grenade_throw_phase == guest.GrenadeThrow.FOLLOW_THROUGH
			heard_pin = heard_pin or (is_instance_valid(guest._grenade_hand) and guest._grenade_hand.has_node("pin_pull"))
			heard_lever = heard_lever or world.has_node("Props/GrenadeLever_1/lever_release")
			if host and stage == 0:
				guest.add_grenade(GrenadeModel.Kind.SMOKE, 0)
				stage = 1
			elif not host and stage == 0 and guest.grenade_stock.y == 1:
				guest._request_quick_slot(3)
				stage = 1
			elif not host and stage == 1 and guest.selected_weapon_slot == 3:
				guest._request_throw()
				stage = 2
			elif not host and stage == 2 and guest.grenade_throw_phase == guest.GrenadeThrow.PRIMED and guest._grenade_pose_time >= 0.15:
				guest._request_throw(true)
				stage = 3
			elif host and stage == 1 and guest.grenade_count() == 0 and not get_nodes_in_group("grenade_smoke").is_empty():
				var center: Vector3 = guest.camera.global_position - guest.camera.global_basis.z * 1.5
				var distant_flash: Vector3 = guest.global_position + Vector3.RIGHT * 10.0
				world.launch_grenade(GrenadeModel.Kind.FLASH, Transform3D(Basis.IDENTITY, distant_flash), Vector3.ZERO)
				(world.get_node("Props/Grenade_2") as GameGrenade).detonate()
				world.launch_grenade(GrenadeModel.Kind.FRAG, Transform3D(Basis.IDENTITY, center), Vector3.ZERO)
				(world.get_node("Props/Grenade_3") as GameGrenade).detonate()
				stage = 2
				await create_timer(0.60).timeout
				var feet: Vector3 = guest.global_position + Vector3.UP * 0.08
				world.launch_grenade(GrenadeModel.Kind.FRAG, Transform3D(Basis.IDENTITY, feet), Vector3.ZERO)
				(world.get_node("Props/Grenade_4") as GameGrenade).detonate()
				await create_timer(0.40).timeout
				world.restart_round()
			elif not host and stage == 3 and guest._grenade_screen._flash.color == Color.WHITE and not get_nodes_in_group("grenade_smoke").is_empty() and guest._health < guest.maximum_health and not guest._is_dead:
				stage = 4
			elif not host and stage == 4 and guest._is_dead and guest._health == 0.0:
				stage = 5
			elif (host and stage == 2 or not host and stage == 5) and world.round_generation == 1 and get_nodes_in_group("grenade_smoke").is_empty():
				var cleared: bool = saw_pin and saw_primed and saw_windup and saw_release and heard_pin and heard_lever and guest.grenade_count() == 0 and guest._grenade_screen._flash.color.a == 0.0 and not guest._is_dead and guest._health == guest.maximum_health
				if not cleared:
					print("Observed pin, primed, windup, release: ", [saw_pin, saw_primed, saw_windup, saw_release],
						"; pin and lever audio: ", [heard_pin, heard_lever],
						"; stock, flash, dead, health: ", [guest.grenade_count(), guest._grenade_screen._flash.color.a, guest._is_dead, guest._health])
				# Let both peers observe the completed restart before disconnecting.
				await create_timer(0.6 if host else 0.25).timeout
				world.leave_session(false)
				world.queue_free()
				await process_frame
				print("Grenade ENet smoke check: ", "PASS" if cleared else "FAIL")
				quit(0 if cleared else 1)
				return
		await create_timer(0.016).timeout
	print("Grenade ENet smoke check timed out at stage ", stage)
	world.leave_session(false)
	world.queue_free()
	await process_frame
	quit(1)
