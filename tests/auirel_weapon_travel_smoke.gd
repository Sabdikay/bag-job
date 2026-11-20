extends SceneTree
## Godot --headless --path . --script res://tests/auirel_weapon_travel_smoke.gd

const TEST_ROOM := "res://scenes/greybox_test_room.tscn"
const AUIREL := "res://scenes/levels/auirel.tscn"
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(20.0).timeout.connect(func() -> void:
		push_error("Weapon travel smoke test timed out")
		quit(1))
	await _check_round_trip(PistolWeapon.Kind.PISTOL, 6, 3)
	await _check_round_trip(PistolWeapon.Kind.AR15, 0, 12)
	await _check_both_slots()
	print("Auirel weapon travel smoke check: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_round_trip(kind: PistolWeapon.Kind, initial_ammo: int, return_ammo: int) -> void:
	_check(change_scene_to_file(TEST_ROOM) == OK, "Test Room starts fresh")
	await scene_changed
	var room := current_scene as NetworkWorld
	room.play_offline()
	var player := room.get_node("TestPlayer") as CharacterBody3D
	var stand_path := "Props/PistolStand" if kind == PistolWeapon.Kind.PISTOL else "Props/MiddleDisplay/AR15Pickup"
	var stand := room.get_node(stand_path) as PistolPickup
	_check(stand.interact(player), "Player equips the Test Room weapon")
	stand.weapon.restore_travel_state(PistolWeapon.TravelState.new(kind, initial_ammo, true))

	await _travel(AUIREL)
	player = current_scene.get_node("TestPlayer") as CharacterBody3D
	_check(player.pocket_cash == 1000, "First entry credits $1,000 for Auirel")
	player.pocket_cash = 430
	var weapon := _check_loadout(player, kind, initial_ammo, true)
	var auirel_stand := current_scene.get_node("PistolStand") as PistolPickup
	_check(auirel_stand.taken == (kind == PistolWeapon.Kind.PISTOL), "Only a matching pickup stand is used")
	if weapon != null:
		weapon.restore_travel_state(PistolWeapon.TravelState.new(kind, return_ammo, false))

	await _travel(TEST_ROOM)
	player = current_scene.get_node("TestPlayer") as CharacterBody3D
	_check(player.pocket_cash == 0 and player.capture_travel_inventory().auirel_wallet == 430,
		"Travel carries the Auirel balance separately from Test Room cash")
	weapon = _check_loadout(player, kind, return_ammo, false)
	stand = current_scene.get_node(stand_path) as PistolPickup
	_check(stand.taken and stand.weapon == weapon, "The returning weapon belongs to its Test Room stand")
	_check((current_scene as NetworkWorld).restart_round(), "Test Room can restart after travel")
	for frame: int in 3:
		await process_frame
	stand = current_scene.get_node(stand_path) as PistolPickup
	_check(not stand.taken and player.get_node("Camera3D/PistolMount").get_child_count() == 0,
		"Restart returns the carried weapon to its stand")
	if kind == PistolWeapon.Kind.PISTOL:
		await _travel(AUIREL)
		player = current_scene.get_node("TestPlayer") as CharacterBody3D
		_check(player.pocket_cash == 430, "Returning to Auirel restores the balance without a second cash grant")


func _travel(destination: String) -> void:
	var settings := root.get_node("SettingsMenu") as CanvasLayer
	settings.call("open_settings")
	var button := settings.get_node("%TravelButton") as Button
	_check(button.visible and not button.disabled, "Travel button is available")
	button.pressed.emit()
	await scene_changed
	for frame: int in 3:
		await process_frame
	_check(current_scene.scene_file_path == destination and not paused, "Travel reaches " + destination)


func _check_both_slots() -> void:
	change_scene_to_file(TEST_ROOM)
	await scene_changed
	var room := current_scene as NetworkWorld
	room.play_offline()
	var player := room.get_node("TestPlayer") as CharacterBody3D
	var pistol := room.get_node("Props/PistolStand") as PistolPickup
	var rifle := room.get_node("Props/MiddleDisplay/AR15Pickup") as PistolPickup
	_check(pistol.interact(player) and rifle.interact(player), "Rifle and pistol can both be picked up")
	pistol.weapon.restore_travel_state(PistolWeapon.TravelState.new(PistolWeapon.Kind.PISTOL, 2, false))
	rifle.weapon.restore_travel_state(PistolWeapon.TravelState.new(PistolWeapon.Kind.AR15, 6, true))
	rifle.weapon.reload()
	var mount := player.get_node("Camera3D/PistolMount") as PistolAim
	var rifle_height := mount.position.y
	player._request_quick_slot(2)
	_check(player._pistol == rifle.weapon and not player._can_fire_weapon(), "Switch keeps the old weapon visible and blocks firing while lowering")
	await create_timer(0.11).timeout
	_check(player._pistol == rifle.weapon and mount.visible and mount.position.y < rifle_height - 0.05,
		"The old weapon moves down with the view before the swap")
	await create_timer(0.15).timeout
	_check(player._pistol == pistol.weapon and mount.visible and mount.position.y < -0.45 and not player._can_fire_weapon(),
		"The incoming weapon comes up from below the ready pose")
	await _finish_switch()
	_check(player._pistol == pistol.weapon and not rifle.weapon.is_active() and not rifle.weapon.visible,
		"2 draws the pistol and holsters the rifle")
	player._request_quick_slot(1)
	await _finish_switch()
	_check(player._pistol == rifle.weapon and rifle.weapon.ammo == 6 and rifle.weapon.automatic and rifle.weapon._reload == null,
		"1 redraws the same rifle with its magazine state and cancels the interrupted reload")
	player._request_quick_slot(2)
	await _finish_switch()
	_check(pistol.weapon.capture_travel_state().ammo == 2, "Pistol magazine is independent of rifle")
	player.pocket_cash = 35
	player.buy_smoke(4, 35)
	await _travel(AUIREL)
	player = current_scene.get_node("TestPlayer") as CharacterBody3D
	_check(player.weapon_inventory_mask == 3 and player.equipped_weapon_kind == PistolWeapon.Kind.PISTOL and player.cigar_stock == 1,
		"Both slots, selection, and unused smoke stock travel to Auirel")
	player._request_quick_slot(1)
	await _finish_switch()
	_check(player._pistol.capture_travel_state().ammo == 6, "Holstered magazine survives travel")
	player._request_quick_slot(-2)
	await _finish_switch()
	_check(player._pistol == null and player.weapon_inventory_mask == 3 and player.selected_weapon_slot == 0,
		"Scrolling backward from the rifle reaches bare hands and retains both guns")
	await _travel(TEST_ROOM)
	player = current_scene.get_node("TestPlayer") as CharacterBody3D
	_check(player.weapon_inventory_mask == 3 and player.selected_weapon_slot == 0 and player._pistol == null,
		"Both slots return to Test Room while the player stays unarmed")
	player._request_quick_slot(-1)
	await _finish_switch()
	_check(player._pistol is AR15Weapon and player._pistol.capture_travel_state().ammo == 6,
		"Scrolling forward from bare hands redraws the rifle with its original ammo")
	player._request_quick_slot(0)
	_check((current_scene as NetworkWorld).restart_round(), "Restart succeeds with two owned weapons")
	for frame: int in 3:
		await process_frame
	_check(player.weapon_inventory_mask == 0 and player.cigar_stock == 0 and player.get_node("Camera3D/PistolMount").get_child_count() == 0,
		"Restart clears all inventory and mounted views")
	_check(player.selected_weapon_slot == 0 and not player._can_fire_weapon(),
		"Restart leaves bare hands after canceling an in-flight holster")


func _finish_switch() -> void:
	await create_timer(0.55).timeout


func _check_loadout(
	player: CharacterBody3D, kind: PistolWeapon.Kind, rounds: int, alternate_fire: bool
) -> PistolWeapon:
	var weapon := player.get_node("Camera3D/PistolMount").get_child(0) as PistolWeapon
	_check(weapon != null and weapon.is_active(), "Arriving player has an active mounted weapon")
	if weapon == null:
		return null
	var state := weapon.capture_travel_state()
	_check(state.kind == kind and state.ammo == rounds and state.alternate_fire == alternate_fire,
		"Travel preserves weapon type, %d rounds and fire mode" % rounds)
	return weapon


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
