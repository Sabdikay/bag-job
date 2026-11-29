extends SceneTree
## Run with --headless --path . --script res://tests/weapon_wall_smoke.gd.

const PICKUPS := [^"HK416Pickup", ^"AR15Pickup", ^"PistolPickup", ^"M1911Pickup",
	^"DesertEaglePickup", ^"RevolverPickup", ^"SCARLPickup", ^"AK103Pickup"]
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	var room := current_scene as NetworkWorld
	room.play_offline()
	var player := room.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	player.set_process(false)
	var camera := player.get_node("Camera3D") as Camera3D
	var ray := camera.get_node("InteractionRay") as RayCast3D
	var wall := room.get_node("Props/WeaponWall") as Node3D
	_check(not room.has_node("Props/MiddleDisplay") and not room.has_node("Props/PistolStand")
		and not room.has_node("Props/RevolverStand"), "Floor weapon stands are removed")
	var first := wall.get_node(PICKUPS[0]) as PistolPickup
	var target := first.global_position
	player.global_position = Vector3(target.x, 0.0, target.z - 1.3)
	camera.look_at(target)
	await physics_frame
	player.server_interact(first)
	_check(not first.taken, "The divider blocks pickup from behind")
	for name in PICKUPS:
		var pickup := wall.get_node(name) as PistolPickup
		target = pickup.global_position
		player.global_position = Vector3(target.x, 0.0, target.z + 1.3)
		camera.look_at(target)
		await physics_frame
		ray.force_raycast_update()
		_check(ray.get_collider() == pickup, "%s has an independent interaction area" % name)
		var previous: PistolWeapon = player._pistol
		player._request_interaction()
		if pickup.taken and previous != null and previous.has_animated_stow() and player._pistol == previous:
			await previous.stowed
		_check(pickup.taken and player._pistol == pickup.weapon, "%s can be picked up with E" % name)
	var expected_inventory := 31 | (1 << PistolWeapon.Kind.SCAR_L) | (1 << PistolWeapon.Kind.AK103) | (1 << PistolWeapon.Kind.REVOLVER)
	_check(player.weapon_inventory_mask == expected_inventory,
		"All rack weapons are in inventory")
	player.set_process(true)
	for kind: PistolWeapon.Kind in PistolWeapon.SIDEARM_ORDER:
		if not player.owns_weapon(kind):
			continue
		var previous: PistolWeapon = player._pistol
		player.server_select_quick_slot(2)
		if previous != null and previous.has_animated_stow() and player._pistol == previous:
			await previous.stowed
		while player.weapon_switch_phase != player.WeaponSwitch.READY:
			await process_frame
		_check(player._pistol.kind == kind, "Sidearm slot cycles to %s" % PistolWeapon.Kind.keys()[kind])
	_check(room.restart_round(), "Round restart succeeds")
	await process_frame
	await process_frame
	var fresh_wall := room.get_node("Props/WeaponWall") as Node3D
	for name in PICKUPS:
		var pickup := fresh_wall.get_node(name) as PistolPickup
		_check(not pickup.taken and pickup.weapon.is_visible_in_tree(), "%s returns to its mount" % name)
	_check(player.weapon_inventory_mask == 0, "Restart clears the player's inventory")
	room.queue_free()
	await process_frame
	print("Weapon wall smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		_failures += 1
		push_error(label)
