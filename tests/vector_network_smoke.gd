extends SceneTree
## Run two processes with -- --vector-host and -- --vector-client.

const PORT := 17962
const PICKUP := ^"Props/SMGWeaponWall/UpperLeft/PickupAnchor/VectorPickup"
const LOADOUT := HK416Model.Module.REFLEX | HK416Model.Module.SUPPRESSOR | HK416Model.Module.FOREGRIP


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := "--vector-host" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var world := current_scene as NetworkWorld
	var pickup := world.get_node(PICKUP) as PistolPickup
	var original := pickup.global_transform
	var result := world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	if result != OK:
		quit(1)
		return
	print("Vector ENet ready")
	var stage := 0
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		var guest: CharacterBody3D
		for actor: CharacterBody3D in world._peer_players.values():
			if actor.owner_peer_id != 1:
				guest = actor
		if guest == null:
			await create_timer(.016).timeout
			continue
		if host and stage == 0:
			guest.global_position = Vector3(0, 0, 6)
			if not pickup.interact(guest):
				break
			var weapon := pickup.weapon as VectorWeapon
			weapon.ammo = 13
			weapon.automatic = true
			stage = 1
		elif not host and stage == 0 and guest._pistol is VectorWeapon and pickup.taken:
			if not guest._body_vector_model.is_visible_in_tree() or not guest._pistol.is_visible_in_tree():
				break
			world.request_weapon_module(PistolWeapon.Kind.VECTOR, HK416Model.Module.ACOG, true)
			for flag: int in [HK416Model.Module.REFLEX, HK416Model.Module.SUPPRESSOR, HK416Model.Module.FOREGRIP]:
				world.request_weapon_module(PistolWeapon.Kind.VECTOR, flag, true)
			stage = 1
		elif not host and stage == 1 and pickup.taken and guest._pistol is VectorWeapon:
			if guest._pistol.get_module_mask() == LOADOUT and guest._body_vector_model.module_mask == LOADOUT:
				guest._request_drop_weapon()
				stage = 2
		elif stage == (1 if host else 2) and not pickup.taken and pickup.global_position.distance_to(original.origin) > 1.0:
			if host:
				if (guest._pistol != null or pickup._dropped_state == null
						or pickup._dropped_state.ammo != 13 or not pickup._dropped_state.automatic
						or pickup._dropped_state.module_mask != LOADOUT or guest.vector_modules != LOADOUT):
					break
			elif (guest.pistol_drawn or guest.weapon_inventory_mask != 0 or not pickup.weapon.is_visible_in_tree()
					or pickup.weapon.get_module_mask() != LOADOUT):
				await create_timer(.016).timeout
				continue
			stage = 3
			break
		await create_timer(.016).timeout
	if stage == 3:
		await create_timer(1.0 if host else 0.5).timeout
	world.leave_session(false)
	world.queue_free()
	await process_frame
	print("Vector ENet smoke: %s, stage %d" % ["PASS" if stage == 3 else "FAIL", stage])
	quit(0 if stage == 3 else 1)
