extends SceneTree
## Two-process ENet check for host-authoritative guest firing and player HP/death replication.
## Run in two processes with -- --combat-host and -- --combat-client.

const PORT := 17972
const PICKUP := ^"Props/WeaponWall/PistolPickup"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var is_host := "--combat-host" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var world := current_scene as NetworkWorld
	var pickup := world.get_node(PICKUP) as PistolPickup
	var setup := world.host_enet(PORT) if is_host else world.join_enet("127.0.0.1", PORT)
	if setup != OK:
		push_error("Combat ENet setup failed")
		quit(1)
		return
	var stage := 0
	var deadline := Time.get_ticks_msec() + 25000
	var start_serial := 0
	while Time.get_ticks_msec() < deadline:
		var guest: CharacterBody3D
		for actor: CharacterBody3D in world._peer_players.values():
			if actor.owner_peer_id != 1:
				guest = actor
		if not is_instance_valid(guest):
			await create_timer(0.02).timeout
			continue
		if is_host and stage == 0:
			if not pickup.interact(guest):
				push_error("Host failed to equip pistol on guest")
				quit(1)
				return
			start_serial = guest.robber_fire_serial
			stage = 1
		elif not is_host and stage == 0 and is_instance_valid(guest._pistol) and pickup.taken:
			await create_timer(0.35).timeout
			world.request_weapon_fire()
			world.request_weapon_fire_release()
			stage = 1
		elif is_host and stage == 1 and guest.robber_fire_serial > start_serial:
			print("PASS: Host executed guest fire RPC (serial %d -> %d)" % [start_serial, guest.robber_fire_serial])
			guest.apply_weapon_damage(35.0, "upper_torso")
			stage = 2
		elif not is_host and stage == 1 and is_equal_approx(guest._health, 65.0):
			print("PASS: Guest replicated non-blast damage (HP=%.1f)" % guest._health)
			stage = 2
		elif is_host and stage == 2:
			await create_timer(0.25).timeout
			guest.apply_weapon_damage(200.0, "upper_torso")
			stage = 3
		elif not is_host and stage == 2 and guest._is_dead and guest._health <= 0.0:
			print("PASS: Guest replicated lethal damage and death")
			print("Combat network smoke (client): PASS")
			quit(0)
			return
		elif is_host and stage == 3:
			await create_timer(0.4).timeout
			print("Combat network smoke (host): PASS")
			quit(0)
			return
		await create_timer(0.02).timeout
	push_error("Combat network smoke timed out (%s, stage=%d)" % ["host" if is_host else "client", stage])
	quit(1)
