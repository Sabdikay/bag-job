extends SceneTree
## Run two local instances with -- --scar-host and -- --scar-client.

const PORT := 17979
const PICKUP := ^"Props/WeaponWall/SCARLPickup"
const Module := HK416Model.Module
const LOADOUT := Module.SCOPE_2X | Module.HAND_STOP | Module.LASER


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := "--scar-host" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var room := current_scene as NetworkWorld
	var pickup := room.get_node(PICKUP) as PistolPickup
	var setup := room.host_enet(PORT) if host else room.join_enet("127.0.0.1", PORT)
	if setup != OK:
		push_error("Could not start SCAR-H ENet smoke")
		quit(1)
		return
	print("SCAR-H ENet ready")
	var passed: bool
	if host:
		passed = await _check_host(room, pickup)
	else:
		passed = await _check_guest(room, pickup)
	if passed:
		await create_timer(0.6 if host else 0.25).timeout
	room.leave_session(false)
	room.queue_free()
	await process_frame
	quit(0 if passed else 1)


func _check_host(room: NetworkWorld, pickup: PistolPickup) -> bool:
	var stage := 0
	var partial_ammo := (pickup.weapon as SCARLWeapon).get_magazine_capacity() - 1
	var deadline := Time.get_ticks_msec() + 18000
	while Time.get_ticks_msec() < deadline:
		var guest := _guest(room)
		if guest != null:
			var gun := guest._pistol as SCARLWeapon
			if stage == 0:
				var pistol := room.get_node(^"Props/WeaponWall/PistolPickup") as PistolPickup
				if not pistol.interact(guest) or not pickup.interact(guest):
					break
				stage = 1
			elif stage == 1 and gun != null and gun.get_module_mask() == LOADOUT and gun.can_enter_ads():
				gun.restore_travel_state(PistolWeapon.TravelState.new(gun.kind, partial_ammo, false))
				gun.reload()
				stage = 2
			elif stage == 2 and guest.equipped_weapon_kind == PistolWeapon.Kind.PISTOL:
				gun = pickup.weapon as SCARLWeapon
				var model := gun.model as SCARLModel
				if not gun.is_active() and pickup.taken and gun.ammo == partial_ammo and model.magazine.visible and gun.get_module_mask() == LOADOUT:
					print("PASS SCAR-H ENet host applied guest attachments and preserved them on stow")
					return true
				break
		await create_timer(0.015).timeout
	push_error("SCAR-H ENet host stopped at phase %d" % stage)
	return false


func _check_guest(room: NetworkWorld, pickup: PistolPickup) -> bool:
	var stage := 0
	var deadline := Time.get_ticks_msec() + 18000
	while Time.get_ticks_msec() < deadline:
		var guest := _guest(room)
		if guest != null:
			var gun := guest._pistol as SCARLWeapon
			var body := guest._body_scar_l_model as SCARLModel
			if stage == 0 and gun != null and pickup.taken and guest.scar_l_action.x > 0.1:
				if not gun.is_visible_in_tree() or not body.is_visible_in_tree():
					break
				room.request_weapon_module(PistolWeapon.Kind.SCAR_L, Module.EXTENDED_MAGAZINE, true)
				for flag: int in [Module.SCOPE_2X, Module.HAND_STOP, Module.LASER]:
					guest._request_weapon_module(flag, true)
				stage = 1
			elif stage == 1 and gun != null and guest.scar_l_action.y > SCARLModel.MAG_REMOVED and guest.scar_l_action.y < SCARLModel.MAG_RETURN:
				var model := gun.model as SCARLModel
				if model.magazine.visible or body.magazine.visible or body.module_mask != LOADOUT or gun.get_module_mask() != LOADOUT:
					break
				guest._request_quick_slot(2)
				stage = 2
			elif stage == 2 and gun != null and guest.scar_l_action.x > 0.1:
				stage = 3
			elif stage == 3 and guest.equipped_weapon_kind == PistolWeapon.Kind.PISTOL and not body.is_visible_in_tree():
				print("PASS SCAR-H ENet guest saw shared attachments, magazine extraction and stow")
				return true
		await create_timer(0.015).timeout
	push_error("SCAR-H ENet guest stopped at phase %d" % stage)
	return false


func _guest(room: NetworkWorld) -> CharacterBody3D:
	for actor: CharacterBody3D in room._peer_players.values():
		if actor.owner_peer_id != 1:
			return actor
	return null
