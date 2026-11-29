extends SceneTree
## Run in two processes with -- --shotgun-host and -- --shotgun-client.

const PORT := 17972
const Action := Remington870Model.Action
const PICKUP := ^"Props/ShotgunWeaponWall/Upper/PickupAnchor/Remington870Pickup"
const MOE := Remington870Model.MOE_FORE_END
const CARRIER := Remington870Model.SHELL_CARRIER
const REFLEX := HK416Model.Module.REFLEX
const LOADOUT := MOE | CARRIER | REFLEX


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := "--shotgun-host" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var world := current_scene as NetworkWorld
	var pickup := world.get_node(PICKUP) as PistolPickup
	var setup := world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	if setup != OK:
		push_error("Could not start the Remington 870 ENet test")
		quit(1)
		return
	print("Remington 870 ENet ready")
	var stage := 0
	var deadline := Time.get_ticks_msec() + 16000
	while Time.get_ticks_msec() < deadline:
		var guest: CharacterBody3D
		for actor: CharacterBody3D in world._peer_players.values():
			if actor.owner_peer_id != 1:
				guest = actor
		if is_instance_valid(guest):
			var weapon := guest._pistol as Remington870Weapon
			var action := int(guest.shotgun_action.x)
			if host:
				if stage == 0:
					var sidearm := world.get_node(^"Props/WeaponWall/PistolPickup") as PistolPickup
					if not sidearm.interact(guest) or not pickup.interact(guest):
						break
					stage = 1
				elif stage == 1 and weapon != null and action == Action.READY and weapon.get_module_mask() == LOADOUT:
					if not is_equal_approx(weapon.get_shell_duration(), weapon.tuning.shell_duration * 0.85):
						break
					weapon.restore_travel_state(PistolWeapon.TravelState.new(weapon.kind, 3, false))
					weapon.reload()
					stage = 2
				elif stage == 2 and guest.equipped_weapon_kind == PistolWeapon.Kind.PISTOL:
					var stowed := pickup.weapon as Remington870Weapon
					if stowed.is_active() or stowed.ammo != 3 or not pickup.taken or stowed.get_module_mask() != LOADOUT:
						break
					stage = 4
					break
			else:
				if stage == 0 and weapon != null and pickup.taken:
					if not weapon.is_visible_in_tree() or not guest._body_shotgun_model.is_visible_in_tree():
						break
					var mask: int = guest.weapon_inventory_mask
					if mask & (1 << PistolWeapon.Kind.REMINGTON_870):
						guest._request_weapon_module(MOE, true)
						guest._request_weapon_module(CARRIER, true)
						guest._request_weapon_module(REFLEX, true)
						stage = 1
				elif stage == 1 and weapon != null and action == Action.LOAD and weapon.model.loading_shell.visible:
					if weapon.get_module_mask() != LOADOUT or guest._body_shotgun_model.module_mask != LOADOUT:
						break
					if not _all_modules_visible(weapon.model) or not _all_modules_visible(guest._body_shotgun_model):
						break
					guest._request_quick_slot(2)
					stage = 2
				elif stage == 2 and weapon != null and action == Action.STOW and weapon.model.view_pose.origin.y < -0.03:
					stage = 3
				elif stage == 3 and guest.equipped_weapon_kind == PistolWeapon.Kind.PISTOL and weapon == null:
					if guest._body_shotgun_model.is_visible_in_tree():
						break
					stage = 4
					break
		await create_timer(0.016).timeout
	if stage == 4:
		await create_timer(0.8 if host else 0.25).timeout
	world.leave_session(false)
	world.queue_free()
	await process_frame
	print("Remington 870 ENet smoke: ", "PASS" if stage == 4 else "FAIL at stage %d" % stage)
	quit(0 if stage == 4 else 1)


func _all_modules_visible(model: Remington870Model) -> bool:
	return model._moe_fore_end.is_visible_in_tree() and model.shell_carrier.is_visible_in_tree() and model.optic_mount.is_visible_in_tree()
