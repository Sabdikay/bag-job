extends SceneTree
## Run in two processes with -- --quick-host and -- --quick-client.

const PORT := 17954


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := "--quick-host" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var world := current_scene as NetworkWorld
	var result := world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	if result != OK:
		_finish(false, "ENet failed to start")
		return
	print("Quick bar ENet ready")
	var stage := 0
	var saw_lowering := false
	var saw_drawing := false
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		var guest: CharacterBody3D
		for actor: CharacterBody3D in world._peer_players.values():
			if actor.owner_peer_id != 1:
				guest = actor
		if guest != null:
			if not host and stage == 1 and guest._is_pistol_drawn() and not guest._can_fire_weapon():
				saw_lowering = saw_lowering or guest._pistol is AR15Weapon
				saw_drawing = saw_drawing or (is_instance_valid(guest._pistol) and guest._pistol.kind == PistolWeapon.Kind.PISTOL)
			if host and stage == 0:
				var pistol := world.get_node("Props/PistolStand") as PistolPickup
				var rifle := world.get_node("Props/MiddleDisplay/AR15Pickup") as PistolPickup
				var revolver := world.get_node("Props/RevolverStand") as PistolPickup
				if not revolver.interact(guest) or not pistol.interact(guest) or not rifle.interact(guest):
					_finish(false, "Host could not grant the three pickups to guest")
					return
				guest.pocket_cash = 20
				guest.buy_smoke(3, 20)
				guest.add_grenade(GrenadeModel.Kind.FRAG, 0)
				guest.add_grenade(GrenadeModel.Kind.FLASH, 0)
				# The test grants cash directly, without a cash pickup gesture.
				guest._cash_reach_time = 0.0
				stage = 1
			elif not host and stage == 0 and guest.weapon_inventory_mask == 7 and guest.joint_stock == 1 and guest._can_fire_weapon() and guest._pistol is AR15Weapon:
				guest._request_quick_slot(2)
				stage = 1
			elif not host and stage == 1 and guest._can_fire_weapon() and guest._pistol.kind == PistolWeapon.Kind.PISTOL:
				if not saw_lowering or not saw_drawing:
					_finish(false, "Guest did not see both switch phases (%s / %s)" % [saw_lowering, saw_drawing])
					return
				guest._request_quick_slot(4)
				stage = 2
			elif host and stage == 1 and guest.inventory_smoking:
				if guest._pistol.kind != PistolWeapon.Kind.PISTOL or guest.joint_stock != 0:
					_finish(false, "Host did not validate guest selection and consumption")
					return
				stage = 2
			elif not host and stage == 2 and guest.joint_stock == 0 and guest._smoke_state == SmokingVisual.MOUTH:
				guest._request_quick_slot(0)
				stage = 3
			elif host and stage == 2 and guest.selected_weapon_slot == 0:
				stage = 3
			elif not host and stage == 3 and guest._pistol == null and guest.selected_weapon_slot == 0 and guest.weapon_inventory_mask == 7:
				guest._request_quick_slot(-1)
				stage = 4
			elif not host and stage == 4 and guest._is_grenade_ready() and guest.grenade_kind == GrenadeModel.Kind.FRAG:
				guest._request_quick_slot(guest.SCROLL_NEXT)
				stage = 5
			elif not host and stage == 5 and guest._is_grenade_ready() and guest.grenade_kind == GrenadeModel.Kind.FLASH:
				guest._request_quick_slot(guest.SCROLL_NEXT)
				stage = 6
			elif not host and stage == 6 and guest._can_fire_weapon() and guest._pistol is AR15Weapon:
				guest._request_quick_slot(guest.QuickSlot.SIDEARM)
				stage = 7
			elif not host and stage == 7 and guest._can_fire_weapon() and guest._pistol.kind == PistolWeapon.Kind.PISTOL:
				guest._request_quick_slot(guest.QuickSlot.SIDEARM)
				stage = 8
			elif host and stage == 3 and guest._can_fire_weapon() and guest._pistol is RevolverWeapon:
				guest._pistol.pull_trigger()
				stage = 4
			elif not host and stage == 8 and guest._pistol is RevolverWeapon and guest.revolver_ammo == 5 \
					and guest._pistol.revolver.ammo == 5 and guest._pistol.revolver.spent_mask != 0 and guest._body_revolver.visible:
				if guest.selected_weapon_slot != guest.QuickSlot.SIDEARM or guest.preferred_sidearm_kind != PistolWeapon.Kind.REVOLVER:
					_finish(false, "Guest did not keep the revolver in the shared sidearm slot")
					return
				stage = 9
			elif host and stage == 4 and guest.revolver_ammo == 5 and not guest._pistol.revolver.is_busy():
				guest._pistol.reload()
				stage = 5
			elif not host and stage == 9 and world.has_node("Props/RevolverSpentCase") and guest.revolver_ammo == 0:
				var props := world.get_node("Props")
				if props.find_children("RevolverSpentCase*", "RigidBody3D", false, false).size() != 1 \
						or not props.find_children("RevolverCartridge*", "RigidBody3D", false, false).is_empty():
					_finish(false, "Guest ejection should show the single spent case")
					return
				guest._request_quick_slot(0)
				stage = 10
			elif host and stage == 5 and guest.selected_weapon_slot == 0 and guest.revolver_ammo == 0:
				if not world.has_node("Props/RevolverSpentCase"):
					_finish(false, "Host casing disappeared before round restart")
					return
				if not world.restart_round():
					_finish(false, "Host could not restart")
					return
				stage = 6
			elif stage == (6 if host else 10) and world.round_generation == 1:
				var cleared: bool = guest.weapon_inventory_mask == 0 and guest.joint_stock == 0 and guest._pistol == null \
					and guest.revolver_ammo == 0 and not world.get_node("Props/RevolverStand").taken \
					and not world.has_node("Props/RevolverSpentCase") and guest.grenade_count() == 0
				# Keep the guest registered long enough for the host to check its reset.
				await create_timer(1.0 if host else 0.35).timeout
				world.leave_session(false)
				world.queue_free()
				await process_frame
				_finish(cleared, "Guest quick slots, revolver chambers and ejection, smoking and restart")
				return
		await create_timer(0.016).timeout
	_finish(false, "Quick bar network scenario timed out at stage %d" % stage)


func _finish(passed: bool, message: String) -> void:
	print("Quick bar network smoke: %s — %s" % ["PASS" if passed else "FAIL", message])
	quit(0 if passed else 1)
