extends SceneTree
## Run in two processes with -- --mp5-host and -- --mp5-client.

const PORT := 17966
const PICKUP := ^"Props/SMGWeaponWall/UpperRight/PickupAnchor/MP5Pickup"
const LOADOUT := HK416Model.Module.FOREGRIP | HK416Model.Module.REFLEX | HK416Model.Module.SUPPRESSOR
const LASER_LOADOUT := LOADOUT | HK416Model.Module.LASER
const LIGHT_LOADOUT := LOADOUT | HK416Model.Module.FLASHLIGHT
const LASER := ^"AccessoryMounts/LeftRail/SideLaser"
const LIGHT := ^"AccessoryMounts/Side/SideFlashlight"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := "--mp5-host" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var world := current_scene as NetworkWorld
	var pickup := world.get_node(PICKUP) as PistolPickup
	var setup := world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	if setup != OK:
		push_error("MP5 ENet setup failed")
		quit(1)
		return
	print("MP5 ENet ready")
	var stage := 0
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		var guest: CharacterBody3D
		for actor: CharacterBody3D in world._peer_players.values():
			if actor.owner_peer_id != 1:
				guest = actor
		if not is_instance_valid(guest):
			await create_timer(0.016).timeout
			continue
		if host and stage == 0:
			if not pickup.interact(guest):
				break
			stage = 1
		elif not host and stage == 0 and guest._pistol is MP5Weapon and pickup.taken:
			if guest._pistol.get_module_mask() != 0:
				break
			for flag: int in [HK416Model.Module.ACOG, HK416Model.Module.FLASH_HIDER,
					HK416Model.Module.REFLEX, HK416Model.Module.FOREGRIP, HK416Model.Module.SUPPRESSOR,
					HK416Model.Module.LASER]:
				world.request_weapon_module(PistolWeapon.Kind.MP5, flag, true)
			stage = 1
		elif stage == 1 and guest._pistol is MP5Weapon and guest.mp5_modules == LASER_LOADOUT:
			var weapon := guest._pistol as MP5Weapon
			var body := guest._body_mp5_model as SMGModel
			if (weapon.get_module_mask() == LASER_LOADOUT and body.module_mask == LASER_LOADOUT
					and body.get_node(^"ReflexSight").is_visible_in_tree()
					and body.get_node(^"Suppressor").is_visible_in_tree()
					and body.get_node(^"MountParts/VerticalForegrip").is_visible_in_tree()
					and body.get_node(LASER).is_visible_in_tree()):
				var body_projector := body.get_node(LASER).get_node(^"Projector")
				var view_projector := weapon.model.get_node(LASER).get_node(^"Projector")
				if body_projector.is_physics_processing() != host or view_projector.is_physics_processing() == host:
					break
				if not host and (not weapon.model.get_node(^"ReflexSight").is_visible_in_tree()
						or not weapon.model.get_node(^"Suppressor").is_visible_in_tree()
						or not weapon.model.get_node(^"MountParts/VerticalForegrip").is_visible_in_tree()
						or not weapon.model.get_node(LASER).is_visible_in_tree()):
					break
				if not host:
					world.request_weapon_module(PistolWeapon.Kind.MP5, HK416Model.Module.FLASHLIGHT, true)
				stage = 2
		elif stage == 2 and guest._pistol is MP5Weapon and guest.mp5_modules == LIGHT_LOADOUT:
			var weapon := guest._pistol as MP5Weapon
			var body := guest._body_mp5_model as SMGModel
			if weapon.get_module_mask() == LIGHT_LOADOUT and body.module_mask == LIGHT_LOADOUT:
				var body_light := body.get_node(LIGHT).get_node(^"Light") as SpotLight3D
				var view_light := weapon.model.get_node(LIGHT).get_node(^"Light") as SpotLight3D
				if (not body.get_node(LIGHT).is_visible_in_tree() or body.get_node(LASER).visible
						or weapon.model.get_node(LASER).visible or body_light.is_visible_in_tree() != host
						or view_light.is_visible_in_tree() == host):
					break
				stage = 3
				break
		await create_timer(0.016).timeout
	if stage == 3:
		await create_timer(1.0 if host else 0.4).timeout
	world.leave_session(false)
	world.queue_free()
	await process_frame
	print("MP5 ENet smoke: ", "PASS" if stage == 3 else "FAIL at stage %d" % stage)
	quit(0 if stage == 3 else 1)
