extends SceneTree
## Run in two processes with -- --reflex-host and -- --reflex-client.

const PORT := 17959
const REFLEX := HK416Model.Module.REFLEX
const SUPPRESSOR := HK416Model.Module.SUPPRESSOR
const LASER := HK416Model.Module.LASER
const FLASHLIGHT := HK416Model.Module.FLASHLIGHT
const LOADOUT := REFLEX | SUPPRESSOR | LASER
const FLASHLIGHT_LOADOUT := REFLEX | SUPPRESSOR | FLASHLIGHT
const COLT_LOADOUT := SUPPRESSOR | FLASHLIGHT | HK416Model.Module.EXTENDED_MAGAZINE


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := "--reflex-host" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var world := current_scene as NetworkWorld
	var result := world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	if result != OK:
		quit(1)
		return
	print("Beretta ENet ready")
	var stage := 0
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		var guest: CharacterBody3D
		for actor: CharacterBody3D in world._peer_players.values():
			if actor.owner_peer_id != 1:
				guest = actor
		if guest == null:
			await process_frame
			continue
		if host and stage == 0:
			var colt := world.get_node(^"Props/WeaponWall/M1911Pickup") as PistolPickup
			var beretta := world.get_node(^"Props/WeaponWall/PistolPickup") as PistolPickup
			if not colt.interact(guest) or not beretta.interact(guest):
				break
			stage = 1
		if not is_instance_valid(guest._pistol):
			await process_frame
			continue
		if not host:
			if stage == 0 and guest._pistol is BerettaWeapon:
				guest._request_weapon_module(REFLEX, true)
				guest._request_weapon_module(SUPPRESSOR, true)
				guest._request_weapon_module(LASER, true)
				stage = 1
			elif (stage in [1, 3] and guest._pistol is BerettaWeapon
					and guest._pistol.get_module_mask() == LOADOUT
					and guest._body_original_pistol.get_module_mask() == LOADOUT):
				if stage == 1:
					guest._request_quick_slot(2)
					stage = 2
				else:
					guest._request_weapon_module(FLASHLIGHT, true)
					stage = 4
			elif (stage == 2 and guest._pistol.kind == PistolWeapon.Kind.M1911
					and guest._pistol.get_module_mask() == 0 and not guest._body_original_pistol.is_visible_in_tree()):
				guest._request_weapon_module(SUPPRESSOR, true)
				guest._request_weapon_module(FLASHLIGHT, true)
				guest._request_weapon_module(HK416Model.Module.EXTENDED_MAGAZINE, true)
				stage = 8
			elif (stage == 8 and guest._pistol.get_module_mask() == COLT_LOADOUT
					and guest._body_m1911.get_module_mask() == COLT_LOADOUT):
				var colt_action := guest._pistol.pistol as ModularSidearmAction
				if (colt_action.magazine_size != 10 or not colt_action.extended_magazine.is_visible_in_tree()
						or not colt_action.flashlight.get_node(^"Light").is_visible_in_tree()
						or guest._body_m1911.flashlight.get_node(^"Light").is_visible_in_tree()):
					break
				guest._request_quick_slot(2)
				stage = 3
			elif (stage == 4 and guest._pistol.get_module_mask() == FLASHLIGHT_LOADOUT
					and guest._body_original_pistol.get_module_mask() == FLASHLIGHT_LOADOUT):
				var local_action := guest._pistol.pistol as ModularSidearmAction
				if (not local_action.flashlight.get_node(^"Light").is_visible_in_tree()
						or guest._body_original_pistol.flashlight.get_node(^"Light").is_visible_in_tree()):
					break
				guest._request_weapon_module(FLASHLIGHT, false)
				guest._request_weapon_module(SUPPRESSOR, false)
				stage = 5
			elif (stage == 5 and guest._pistol.get_module_mask() == REFLEX
					and guest._body_original_pistol.get_module_mask() == REFLEX):
				guest._request_weapon_module(REFLEX, false)
				stage = 6
			elif (stage == 6 and guest.beretta_modules == 0
					and guest._pistol.get_module_mask() == 0 and guest._body_original_pistol.get_module_mask() == 0):
				stage = 7
				break
		elif stage == 1 and guest.beretta_modules == LOADOUT and guest._body_original_pistol.get_module_mask() == LOADOUT:
			if not guest._body_original_pistol.laser.get_node(^"Projector").is_physics_processing():
				break
			stage = 2
		elif (stage == 2 and guest._pistol.kind == PistolWeapon.Kind.M1911
				and guest._owned_weapons[PistolWeapon.Kind.PISTOL].get_module_mask() == LOADOUT):
			if guest._pistol.get_module_mask() == COLT_LOADOUT:
				if (guest._body_m1911.get_module_mask() != COLT_LOADOUT
						or not guest._body_m1911.extended_magazine.is_visible_in_tree()
						or not guest._body_m1911.flashlight.get_node(^"Light").is_visible_in_tree()):
					break
				stage = 3
		elif stage == 3 and guest._body_original_pistol.get_module_mask() == FLASHLIGHT_LOADOUT:
			if (not guest._body_original_pistol.flashlight.get_node(^"Light").is_visible_in_tree()
					or guest._body_original_pistol.laser.get_node(^"Projector").is_physics_processing()):
				break
			stage = 4
		elif (stage == 4 and guest._pistol is BerettaWeapon and guest._pistol.get_module_mask() == 0
				and guest._body_original_pistol.get_module_mask() == 0
				and guest._owned_weapons[PistolWeapon.Kind.M1911].get_module_mask() == COLT_LOADOUT):
			stage = 7
			break
		await create_timer(0.016).timeout
	var passed := stage == 7
	if passed:
		await create_timer(1.0 if host else 0.5).timeout
	world.leave_session(false)
	world.queue_free()
	await process_frame
	print("Beretta ENet smoke: %s (stage %d)" % ["PASS" if passed else "FAIL", stage])
	quit(0 if passed else 1)
