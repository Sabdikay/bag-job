extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var room := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(room)
	current_scene = room
	room.play_offline()
	var player := room.get_node("TestPlayer") as CharacterBody3D
	var stand := room.get_node("Props/WeaponWall/AR15Pickup") as PistolPickup
	player.equip_pistol(stand.weapon)
	var rifle := player._pistol as HK416Weapon
	var hands: PistolHands = player._pistol_hands
	var stock := rifle._magazine.get_node(^"Magazine") as Node3D
	var extended := rifle._magazine.get_node(^"ExtendedMagazine") as Node3D
	assert(stock.is_visible_in_tree() and not extended.visible, "The new stock magazine is the default")
	assert(stock.scene_file_path == "res://assets/weapons/cartoon_ar15/stock_magazine.glb", "The stock slot loads the new model")
	assert(not rifle.model.get_node(^"Model/Magazine").visible, "The original magazine mesh is hidden")
	await _check_reload(rifle, hands, player._skeleton, 30)

	player.server_set_weapon_module(HK416Model.Module.EXTENDED_MAGAZINE, true)
	var body_pivot := player._body_rifle_model.get_node(^"Model/MagazinePivot") as Node3D
	assert(extended.is_visible_in_tree() and not stock.visible, "The longer magazine replaces the stock model")
	assert(body_pivot.get_node(^"ExtendedMagazine").is_visible_in_tree(), "The body view shows the longer magazine")
	assert(extended.scene_file_path == "res://assets/weapons/hk416/extended_magazine.glb", "Both rifles use the same extended model")
	assert(rifle.ammo == 30, "Installing the new module preserves loaded rounds")
	await _check_reload(rifle, hands, player._skeleton, 40)

	rifle.ammo -= 1
	rifle.reload()
	for frame: int in 15:
		await process_frame
	rifle.deactivate()
	rifle.activate(player)
	hands.follow(rifle)
	assert(rifle.get_reload_hand_weight() == 0 and rifle._magazine.position.is_equal_approx(rifle._magazine_rest), "Cancelled reload restores magazine and hand")
	assert(hands._left_ik.target.origin.distance_to(rifle.left_hand_grip.global_position) < 0.005, "Cancellation restores the foregrip")
	player.server_set_weapon_module(HK416Model.Module.EXTENDED_MAGAZINE, false)
	assert(stock.visible and not extended.visible and rifle.ammo == 30, "Removing the module restores the stock magazine")
	print("AR-15 reload smoke: PASS")
	quit()


func _check_reload(rifle: AR15Weapon, hands: PistolHands, skeleton: Skeleton3D, capacity: int) -> void:
	assert(rifle.get_magazine_capacity() == capacity, "Magazine has the selected capacity")
	rifle.restore_travel_state(PistolWeapon.TravelState.new(PistolWeapon.Kind.AR15, 0, false))
	assert(rifle._magazine_detail._rounds.size() == 6, "Magazine contains staggered cartridges")
	for round_node: Node3D in rifle._magazine_detail._rounds:
		assert(not round_node.visible, "Empty magazine does not display rounds")
	rifle.reload()
	var removal := false
	var belt_pickup := false
	var insertion := false
	var dropped := false
	for frame: int in 90:
		await process_frame
		hands.follow(rifle)
		assert(hands._right_ik.target.origin.distance_to(rifle.right_hand_grip.global_position) < 0.005, "Right hand stays on the rifle")
		if rifle._reload != null:
			var time := rifle._reload.get_total_elapsed_time()
			if time > 0.10 and time < 1.05:
				assert(hands._left_ik.target.origin.distance_to(rifle.get_reload_hand_target().origin) < 0.005, "Support hand follows the magazine")
				removal = removal or time < 0.30
				insertion = insertion or time > 0.88
				var handoff := rifle._magazine_handoff
				dropped = dropped or (is_instance_valid(handoff._discarded) and handoff._discarded.visible and not rifle._magazine.visible)
				var pocket := rifle.ReloadHandoff.pocket(skeleton)
				if capacity > AR15Weapon.MAGAZINE_SIZE:
					pocket += rifle._magazine.global_basis * Vector3(0, -0.025, 0.004)
				belt_pickup = belt_pickup or (time >= 0.58 and time < 0.62 and rifle._magazine.visible
					and hands._left_ik.target.origin.distance_to(pocket) < 0.02)
	assert(removal and dropped and belt_pickup and insertion, "Empty magazine falls and the replacement comes from the belt")
	assert(rifle._reload == null and rifle.ammo == capacity, "Reload finishes and refills ammo")
	assert(rifle._magazine_detail._rounds[0].visible, "Replacement magazine contains visible rounds")
	assert(rifle._magazine.position.is_equal_approx(rifle._magazine_rest), "Magazine is fully seated")
	assert(hands._left_ik.target.origin.distance_to(rifle.left_hand_grip.global_position) < 0.005, "Support hand returns to the foregrip")
