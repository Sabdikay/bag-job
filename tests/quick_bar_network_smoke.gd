extends SceneTree
## Run in two processes with -- --quick-host and -- --quick-client.

const PORT := 17954
const EXPECTED_INVENTORY := 31 | (1 << PistolWeapon.Kind.MP5) | (1 << PistolWeapon.Kind.REVOLVER)
const MP5_PICKUP := ^"Props/SMGWeaponWall/UpperRight/PickupAnchor/MP5Pickup"
const AR_LOADOUT := HK416Model.Module.REFLEX | HK416Model.Module.FOREGRIP | HK416Model.Module.COMPENSATOR | HK416Model.Module.EXTENDED_MAGAZINE
const HK_COMMON_MODULES := (HK416Model.Module.SCOPE_2X | HK416Model.Module.ANGLED_GRIP
	| HK416Model.Module.EXTENDED_MAGAZINE | HK416Model.Module.LASER)
const HK_LOADOUT := HK_COMMON_MODULES | HK416Model.Module.FLASH_HIDER
const HK_STOP_LOADOUT := (HK_LOADOUT & ~(HK416Model.GRIPS | HK416Model.SIDE_MODULES)
	| HK416Model.Module.HAND_STOP | HK416Model.Module.FLASHLIGHT)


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
	var deadline := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < deadline:
		var guest: CharacterBody3D
		for actor: CharacterBody3D in world._peer_players.values():
			if actor.owner_peer_id != 1:
				guest = actor
		if guest != null:
			if not host and stage == 1:
				saw_lowering = saw_lowering or (guest.weapon_switch_phase == guest.WeaponSwitch.LOWERING
					and guest.equipped_weapon_kind == PistolWeapon.Kind.AR15)
				saw_drawing = saw_drawing or (guest.weapon_switch_phase == guest.WeaponSwitch.RAISING
					and guest.equipped_weapon_kind == PistolWeapon.Kind.PISTOL)
			if host and stage == 0:
				var pistol := world.get_node("Props/WeaponWall/PistolPickup") as PistolPickup
				var rifle := world.get_node("Props/WeaponWall/AR15Pickup") as PistolPickup
				var colt := world.get_node("Props/WeaponWall/M1911Pickup") as PistolPickup
				var hk := world.get_node("Props/WeaponWall/HK416Pickup") as PistolPickup
				var eagle := world.get_node("Props/WeaponWall/DesertEaglePickup") as PistolPickup
				var mp5 := world.get_node(MP5_PICKUP) as PistolPickup
				var revolver := world.get_node("Props/WeaponWall/RevolverPickup") as PistolPickup
				if (not eagle.interact(guest, false) or not colt.interact(guest, false)
						or not hk.interact(guest, false) or not mp5.interact(guest, false)
						or not revolver.interact(guest, false) or not pistol.interact(guest, false)
						or not rifle.interact(guest, false)):
					_finish(false, "Host could not grant the wall weapons and revolver to guest")
					return
				stage = 1
			elif not host and stage == 0 and guest.weapon_inventory_mask == EXPECTED_INVENTORY and guest.pistol_drawn and is_instance_valid(guest._pistol) and guest._pistol.kind == PistolWeapon.Kind.AR15:
				if not _wall_weapons_visible(world, false):
					await process_frame
					continue
				guest._request_weapon_module(HK416Model.Module.REFLEX, true)
				guest._request_weapon_module(HK416Model.Module.FOREGRIP, true)
				guest._request_weapon_module(HK416Model.Module.COMPENSATOR, true)
				guest._request_weapon_module(HK416Model.Module.EXTENDED_MAGAZINE, true)
				guest._request_weapon_module(HK416Model.Module.LASER, true)
				stage = 12
			elif not host and stage == 12 and _has_ar_loadout(guest):
				world.request_weapon_module(PistolWeapon.Kind.HK416, HK416Model.Module.SUPPRESSOR, true)
				guest._request_quick_slot(1)
				stage = 5
			elif not host and stage == 5 and is_instance_valid(guest._pistol) and guest._pistol.kind == PistolWeapon.Kind.HK416:
				if not guest._body_rifle_model.is_visible_in_tree() or not world.get_node("Props/WeaponWall/HK416Pickup").taken:
					_finish(false, "Missing replicated HK416 body or pickup state")
					return
				if guest._pistol.model.module_mask != HK416Model.STANDARD:
					_finish(false, "Changing AR-15 modules also changed the HK416")
					return
				guest._request_weapon_module(HK416Model.Module.SCOPE_2X, true)
				guest._request_weapon_module(HK416Model.Module.ANGLED_GRIP, true)
				guest._request_weapon_module(HK416Model.Module.EXTENDED_MAGAZINE, true)
				guest._request_weapon_module(HK416Model.Module.LASER, true)
				guest._request_weapon_module(HK416Model.Module.SUPPRESSOR, true)
				stage = 7
			elif not host and stage == 7 and guest._pistol is HK416Weapon and guest._pistol.model.module_mask == (HK_COMMON_MODULES | HK416Model.Module.SUPPRESSOR):
				guest._request_weapon_module(HK416Model.Module.MUZZLE_BRAKE, true)
				stage = 8
			elif not host and stage == 8 and guest._pistol is HK416Weapon and guest._pistol.model.module_mask == (HK_COMMON_MODULES | HK416Model.Module.MUZZLE_BRAKE):
				guest._request_weapon_module(HK416Model.Module.COMPENSATOR, true)
				stage = 9
			elif not host and stage == 9 and guest._pistol is HK416Weapon and guest._pistol.model.module_mask == (HK_COMMON_MODULES | HK416Model.Module.COMPENSATOR):
				guest._request_weapon_module(HK416Model.Module.FLASH_HIDER, true)
				stage = 10
			elif not host and stage == 10 and guest._pistol is HK416Weapon and guest._pistol.model.module_mask == HK_LOADOUT and guest._body_rifle_model.module_mask == HK_LOADOUT:
				for part: String in ["Scope2X", "FlashHider", "AngledForegrip", "Model/MagazinePivot/ExtendedMagazine", "SideLaser"]:
					if not guest._pistol.model.get_node(part).is_visible_in_tree() or not guest._body_rifle_model.get_node(part).is_visible_in_tree():
						_finish(false, "Guest is missing replicated " + part)
						return
				guest._request_weapon_module(HK416Model.Module.HAND_STOP, true)
				guest._request_weapon_module(HK416Model.Module.FLASHLIGHT, true)
				stage = 11
			elif not host and stage == 11 and guest._pistol is HK416Weapon and guest._pistol.model.module_mask == HK_STOP_LOADOUT and guest._body_rifle_model.module_mask == HK_STOP_LOADOUT:
				for model: HK416Model in [guest._pistol.model, guest._body_rifle_model]:
					if not model.get_node("HandStop").is_visible_in_tree() or model.get_node("AngledForegrip").visible:
						_finish(false, "Guest hand stop did not replace the angled grip")
						return
				if not is_equal_approx(guest.pistol_mount._ads_entry_time_scale, 0.8):
					_finish(false, "Guest did not apply the hand stop's ADS bonus")
					return
				if (not guest._pistol.model.get_node(^"SideFlashlight/Light").is_visible_in_tree()
						or not guest._body_rifle_model.get_node(^"SideFlashlight").is_visible_in_tree()
						or guest._body_rifle_model.get_node(^"SideFlashlight/Light").is_visible_in_tree()
						or guest._pistol.model.get_node(^"SideLaser").visible):
					_finish(false, "The guest flashlight should replace the laser and cast one local beam")
					return
				guest._request_quick_slot(1)
				stage = 15
			elif not host and stage == 15 and guest._pistol is MP5Weapon:
				if (not guest._pistol.is_visible_in_tree() or not guest._body_mp5_model.is_visible_in_tree()
						or guest._body_hk416_model.is_visible_in_tree() or not world.get_node(MP5_PICKUP).taken):
					_finish(false, "Missing replicated MP5 view, body or rack state")
					return
				guest._request_quick_slot(1)
				stage = 13
			elif not host and stage == 13 and _has_ar_loadout(guest) and guest._can_fire_weapon():
				guest._request_quick_slot(2)
				stage = 1
			elif not host and stage == 1 and is_instance_valid(guest._pistol) and guest._pistol.kind == PistolWeapon.Kind.PISTOL and guest._can_fire_weapon():
				guest._request_quick_slot(2)
				stage = 4
			elif host and stage == 1 and guest.equipped_weapon_kind == PistolWeapon.Kind.M1911:
				var hk416 := guest._owned_weapons[PistolWeapon.Kind.HK416] as HK416Weapon
				var ar15 := guest._owned_weapons[PistolWeapon.Kind.AR15] as HK416Weapon
				if (hk416.model.module_mask != HK_STOP_LOADOUT or hk416.get_magazine_capacity() != 40
						or ar15.model.module_mask != AR_LOADOUT or ar15.get_magazine_capacity() != 40):
					_finish(false, "Host did not keep separate loadouts for the guest's rifles")
					return
				# Pocketing cash temporarily holsters the weapon. Run the purchase
				# after the rifle/sidearm cycle so the scenarios stay independent.
				guest.pocket_cash = 20
				stage = 16
			elif host and stage == 16 and guest._is_pistol_drawn():
				# Publish the purchase once the host can process another weapon cycle.
				guest.buy_smoke(3, 20)
				stage = 6
			elif not host and stage == 4 and guest.joint_stock == 1 and guest.pistol_drawn and is_instance_valid(guest._pistol) and guest._pistol.kind == PistolWeapon.Kind.M1911:
				if not guest._body_m1911.is_visible_in_tree() or not world.get_node("Props/WeaponWall/M1911Pickup").taken:
					_finish(false, "Missing replicated Colt body or pickup state")
					return
				var npc := world.get_node("Officer")
				var region := npc.get_node("DamageHitboxes/Head") as DamageHitbox
				var shot := WeaponHit.new(guest._pistol.profile, {"collider": region, "position": region.global_position}, Vector3.FORWARD)
				var hp: float = npc.get_health()
				if PistolWeapon.DAMAGE_RULES.apply_hit(npc, shot) != 0.0 or npc.get_health() != hp:
					_finish(false, "Guest applied local damage")
					return
				guest._request_quick_slot(2)
				stage = 14
			elif not host and stage == 14 and is_instance_valid(guest._pistol) and guest._pistol.kind == PistolWeapon.Kind.DESERT_EAGLE:
				if (not guest._body_desert_eagle.is_visible_in_tree() or guest._body_m1911.is_visible_in_tree()
						or not world.get_node("Props/WeaponWall/DesertEaglePickup").taken):
					_finish(false, "Missing replicated Desert Eagle body or pickup state")
					return
				guest._request_quick_slot(guest.QuickSlot.SMOKE_ACTION)
				stage = 2
			elif host and stage == 6 and guest.inventory_smoking:
				if guest._pistol.kind != PistolWeapon.Kind.DESERT_EAGLE or guest.joint_stock != 0:
					_finish(false, "Host did not validate guest selection and consumption")
					return
				stage = 2
			elif not host and stage == 2 and guest.joint_stock == 0 and guest._smoke_state == SmokingVisual.MOUTH:
				guest._request_quick_slot(0)
				stage = 3
			elif host and stage == 2 and guest.selected_weapon_slot == 0:
				stage = 3
			elif not host and stage == 3 and guest._pistol == null and guest.selected_weapon_slot == 0:
				if guest.weapon_inventory_mask != EXPECTED_INVENTORY or not (saw_lowering and saw_drawing):
					_finish(false, "Guest inventory %d, saw lowering %s and drawing %s" % [guest.weapon_inventory_mask, saw_lowering, saw_drawing])
					return
				guest._request_quick_slot(guest.SCROLL_PREVIOUS)
				stage = 30
			elif host and stage == 3 and guest._can_fire_weapon() and guest._pistol is RevolverWeapon:
				guest._pistol.pull_trigger()
				stage = 4
			elif not host and stage == 30 and guest._pistol is RevolverWeapon and guest.revolver_ammo == 5 \
					and guest._pistol.revolver.ammo == 5 and guest._pistol.revolver.spent_mask != 0 and guest._body_revolver.visible:
				if guest.selected_weapon_slot != guest.QuickSlot.SIDEARM or guest.preferred_sidearm_kind != PistolWeapon.Kind.REVOLVER:
					_finish(false, "Guest did not keep the revolver in the shared sidearm slot")
					return
				stage = 31
			elif host and stage == 4 and guest.revolver_ammo == 5 and not guest._pistol.revolver.is_busy():
				guest._pistol.reload()
				stage = 5
			elif not host and stage == 31 and world.has_node("Props/RevolverSpentCase") and guest.revolver_ammo == 0:
				var props := world.get_node("Props")
				if props.find_children("RevolverSpentCase*", "RigidBody3D", false, false).size() != 1 \
						or not props.find_children("RevolverCartridge*", "RigidBody3D", false, false).is_empty():
					_finish(false, "Guest ejection should show the single spent case")
					return
				guest._request_quick_slot(0)
				stage = 32
			elif host and stage == 5 and guest.selected_weapon_slot == 0 and guest.revolver_ammo == 0:
				if not world.has_node("Props/RevolverSpentCase"):
					_finish(false, "Host casing disappeared before round restart")
					return
				if not world.restart_round():
					_finish(false, "Host could not restart")
					return
				stage = 33
			elif stage == (33 if host else 32) and world.round_generation == 1:
				var cleared: bool = guest.weapon_inventory_mask == 0 and guest.joint_stock == 0 and guest._pistol == null
				cleared = cleared and _wall_weapons_visible(world, true)
				# Keep the guest registered long enough for both processes to inspect its reset.
				await create_timer(1.0 if host else 0.5).timeout
				world.leave_session(false)
				world.queue_free()
				await process_frame
				_finish(cleared, "Guest quick slots, revolver chambers and ejection, smoking and restart")
				return
		await create_timer(0.016).timeout
	_finish(false, "Quick bar network scenario timed out at stage %d" % stage)


func _has_ar_loadout(guest: CharacterBody3D) -> bool:
	var rifle := guest._pistol as HK416Weapon
	return (is_instance_valid(rifle) and rifle.kind == PistolWeapon.Kind.AR15
		and rifle.model.module_mask == AR_LOADOUT and guest._body_rifle_model.module_mask == AR_LOADOUT
		and rifle.get_magazine_capacity() == 40
		and rifle._magazine.get_node(^"ExtendedMagazine").is_visible_in_tree()
		and guest._body_rifle_model.get_node(^"Model/MagazinePivot/ExtendedMagazine").is_visible_in_tree())


func _wall_weapons_visible(world: NetworkWorld, available: bool) -> bool:
	for stand in world._weapon_stands:
		var collected := (EXPECTED_INVENTORY & (1 << stand.weapon.kind)) != 0
		var stand_available := available or not collected
		if stand.taken == stand_available or stand.weapon.is_visible_in_tree() != stand_available:
			return false
	return world._weapon_stands.size() == PistolWeapon.Kind.size()


func _finish(passed: bool, message: String) -> void:
	print("Quick bar network smoke: %s — %s" % ["PASS" if passed else "FAIL", message])
	quit(0 if passed else 1)
