extends SceneTree
## Run in two processes with -- --ak103-host and -- --ak103-client.

const PORT := 17981
const PICKUP := ^"Props/WeaponWall/AK103Pickup"
const WEAPON := preload("res://scenes/objects/ak103_weapon.tscn")
const MODULES := [HK416Model.Module.SCOPE_2X, HK416Model.Module.SUPPRESSOR,
	HK416Model.Module.EXTENDED_MAGAZINE]
const LOADOUT := HK416Model.Module.SCOPE_2X | HK416Model.Module.SUPPRESSOR \
	| HK416Model.Module.EXTENDED_MAGAZINE


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := "--ak103-host" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var world := current_scene as NetworkWorld
	var pickup := world.get_node(PICKUP) as PistolPickup
	var setup := world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	if setup != OK:
		push_error("Could not start the AK-103 ENet test")
		quit(1)
		return
	print("AK-103 ENet ready")
	var passed: bool
	if host:
		passed = await _host(world, pickup)
	else:
		passed = await _client(world, pickup)
	if passed:
		await create_timer(0.65 if host else 0.2).timeout
	world.leave_session(false)
	world.queue_free()
	await process_frame
	quit(0 if passed else 1)


func _host(world: NetworkWorld, pickup: PistolPickup) -> bool:
	var host_gun := WEAPON.instantiate() as AK103Weapon
	world._host_player.equip_pistol(host_gun)
	host_gun.set_modules(HK416Model.Module.SUPPRESSOR)
	var stage := 0
	var deadline := Time.get_ticks_msec() + 18000
	while Time.get_ticks_msec() < deadline:
		var guest := _guest(world)
		if guest != null:
			var gun := guest._pistol as AK103Weapon
			if stage == 0:
				var sidearm := world.get_node(^"Props/WeaponWall/PistolPickup") as PistolPickup
				if not sidearm.interact(guest) or not pickup.interact(guest):
					break
				stage = 1
			elif stage == 1 and gun != null and gun.get_module_mask() == LOADOUT \
					and gun.get_magazine_capacity() == 40 and gun.can_enter_ads() and host_gun.can_enter_ads():
				host_gun.pull_trigger()
				stage = 2
			elif stage == 2 and gun != null and host_gun.ammo == 29:
				host_gun.release_trigger()
				gun.restore_travel_state(PistolWeapon.TravelState.new(gun.kind, 29, false))
				gun.reload()
				stage = 3
			elif stage == 3 and guest.equipped_weapon_kind == PistolWeapon.Kind.PISTOL:
				var stowed := pickup.weapon as AK103Weapon
				var model := stowed.model as AK103Model
				if not stowed.is_active() and stowed.ammo == 29 and model.magazine.visible and pickup.taken \
						and stowed.get_module_mask() == LOADOUT:
					print("PASS AK-103 host applied guest modules and preserved them and ammo after canceling reload on stow")
					return true
				break
		await create_timer(0.015).timeout
	push_error("AK-103 ENet host stopped at phase %d" % stage)
	return false


func _client(world: NetworkWorld, pickup: PistolPickup) -> bool:
	var stage := 0
	var deadline := Time.get_ticks_msec() + 18000
	while Time.get_ticks_msec() < deadline:
		var guest := _guest(world)
		if guest != null:
			var gun := guest._pistol as AK103Weapon
			var body := guest._body_ak103_model as AK103Model
			var action: Vector3 = guest.ak103_action
			var host: CharacterBody3D = world._peer_players[1]
			var shot_audio := host._body_ak103_model.get_node(^"ShotAudio") as AudioStreamPlayer3D
			if stage == 0 and gun != null and pickup.taken and action.x > 0.1:
				if not gun.is_visible_in_tree() or not body.is_visible_in_tree():
					break
				for flag: int in MODULES:
					guest._request_weapon_module(flag, true)
				stage = 1
			elif stage == 1 and host.ak103_action.z > 0 and shot_audio.playing:
				if gun == null or gun.get_module_mask() != LOADOUT or body.module_mask != LOADOUT \
						or shot_audio.bus != &"SuppressedShots":
					break
				stage = 2
			elif stage == 2 and gun != null and action.y > AK103Model.MAG_OUT and action.y < AK103Model.MAG_RETURN:
				if (gun.model as AK103Model).magazine.visible or body.magazine.visible:
					break
				guest._request_quick_slot(2)
				stage = 3
			elif stage == 3 and gun != null and gun.model.view_pose.origin.y < -0.08:
				stage = 4
			elif stage == 4 and guest.equipped_weapon_kind == PistolWeapon.Kind.PISTOL and not body.is_visible_in_tree():
				print("PASS AK-103 guest saw modules in both views, heard the suppressed host shot and saw reload and stow")
				return true
		await create_timer(0.015).timeout
	push_error("AK-103 ENet guest stopped at phase %d" % stage)
	return false


func _guest(world: NetworkWorld) -> CharacterBody3D:
	for actor: CharacterBody3D in world._peer_players.values():
		if actor.owner_peer_id != 1:
			return actor
	return null
