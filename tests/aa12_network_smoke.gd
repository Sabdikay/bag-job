extends SceneTree
## Run in two processes with -- --aa12-host and -- --aa12-client.

const PORT := 17978
const Action := AA12Model.Action
const FINISH := AA12Model.GRAPHITE_FINISH
const PICKUP := ^"Props/ShotgunWeaponWall/Lower/PickupAnchor/AA12Pickup"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := "--aa12-host" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var world := current_scene as NetworkWorld
	var pickup := world.get_node(PICKUP) as PistolPickup
	var setup := world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	if setup != OK:
		push_error("Could not start the AA-12 ENet test")
		quit(1)
		return
	print("AA-12 ENet ready")

	var stage := 0
	var deadline := Time.get_ticks_msec() + 22000
	while Time.get_ticks_msec() < deadline:
		var guest: CharacterBody3D
		for actor: CharacterBody3D in world._peer_players.values():
			if actor.owner_peer_id != 1:
				guest = actor
		if is_instance_valid(guest):
			var gun := guest._pistol as AA12Weapon
			var action := int(guest.aa12_action.x)
			if host:
				if stage == 0:
					var sidearm := world.get_node(^"Props/WeaponWall/PistolPickup") as PistolPickup
					if not sidearm.interact(guest) or not pickup.interact(guest):
						break
					stage = 1
				elif stage == 1 and gun != null and action == Action.READY and gun.get_module_mask() == FINISH:
					gun.restore_travel_state(PistolWeapon.TravelState.new(gun.kind, 3, true))
					gun.reload()
					stage = 2
				elif stage == 2 and guest.equipped_weapon_kind == PistolWeapon.Kind.PISTOL:
					var stowed := pickup.weapon as AA12Weapon
					if stowed.is_active() or stowed.ammo != 3 or stowed.get_module_mask() != FINISH or not pickup.taken:
						break
					stage = 5
					break
			else:
				if stage == 0 and gun != null and pickup.taken and action == Action.DRAW:
					if not gun.is_visible_in_tree() or not guest._body_aa12_model.is_visible_in_tree():
						break
					guest._request_weapon_module(FINISH, true)
					stage = 1
				elif stage == 1 and gun != null and action == Action.RELOAD and guest.aa12_action.y > 0.29:
					if gun.get_module_mask() != FINISH or guest._body_aa12_model.module_mask != FINISH:
						break
					if gun.model.magazine.position.y > -0.16 or guest._body_aa12_model.magazine.position.y > -0.16:
						break
					guest._request_quick_slot(2)
					stage = 2
				elif stage == 2 and gun != null and action == Action.RECOVER:
					stage = 3
				elif stage == 3 and gun != null and action == Action.STOW and gun.model.view_pose.origin.y < -0.035:
					stage = 4
				elif stage == 4 and guest.equipped_weapon_kind == PistolWeapon.Kind.PISTOL and gun == null:
					if guest._body_aa12_model.is_visible_in_tree():
						break
					stage = 5
					break
		await create_timer(0.016).timeout

	if stage == 5:
		await create_timer(0.7 if host else 0.25).timeout
	world.leave_session(false)
	world.queue_free()
	await process_frame
	print("AA-12 ENet smoke: ", "PASS" if stage == 5 else "FAIL at stage %d" % stage)
	quit(0 if stage == 5 else 1)
