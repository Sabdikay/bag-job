extends SceneTree
## godot --headless --fixed-fps 60 --path . --script res://tests/pistol_reload_smoke.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var room := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(room)
	current_scene = room
	room.play_offline()
	var player := room.get_node("TestPlayer") as CharacterBody3D
	var stand := room.get_node("Props/PistolStand") as PistolPickup
	player.equip_pistol(stand.weapon)
	var gun: PistolWeapon = player._pistol
	var hands: PistolHands = player._pistol_hands
	gun.pistol.ammo -= 2
	gun.reload()
	assert(gun.pistol.is_reloading(), "Reload begins")
	var reached_magazine := false
	var inserted_magazine := false
	var dropped := false
	var belt_pickup := false
	for frame: int in 100:
		await process_frame
		if not gun.pistol.is_reloading():
			continue
		hands.follow(gun)
		var time := gun.pistol.anim.current_animation_position
		var hand_target := hands._left_ik.target
		assert(hands._right_ik.target.origin.distance_to(gun.right_hand_grip.global_position) < 0.005, "Right hand holds the pistol during reload")
		if time > 0.2 and time < 0.7:
			assert(hand_target.origin.distance_to(gun.get_reload_hand_target().origin) < 0.01, "Left hand follows the actual magazine")
			reached_magazine = true
		if time > 0.70 and time < 0.79:
			inserted_magazine = true
		var handoff := gun._magazine_handoff
		dropped = dropped or (is_instance_valid(handoff._discarded) and handoff._discarded.visible and not gun._magazine_mesh.visible)
		var pocket := gun.ReloadHandoff.pocket(player._skeleton)
		belt_pickup = belt_pickup or (time >= 0.54 and time < 0.58 and gun._magazine_mesh.visible
			and hand_target.origin.distance_to(pocket) < 0.02)
	assert(reached_magazine and dropped and belt_pickup and inserted_magazine, "The pistol discards its old magazine and loads a fresh one from the belt")
	assert(not gun.pistol.is_reloading() and gun.pistol.ammo == gun.pistol.magazine_size, "Reload finishes and refills ammo")
	hands.follow(gun)
	assert(hands._left_ik.target.origin.distance_to(gun.left_hand_grip.global_position) < 0.005, "Left hand returns to support grip")
	gun.pistol.ammo -= 1
	gun.reload()
	for frame: int in 15:
		await process_frame
	gun.deactivate()
	gun.activate(player)
	player._update_pistol_presentation(0.016)
	assert(gun.get_reload_hand_weight() == 0.0, "Interrupted reload releases the magazine pose")
	assert(hands._left_ik.target.origin.distance_to(gun.left_hand_grip.global_position) < 0.005, "Interrupted reload restores support grip")
	room.queue_free()
	await process_frame
	await process_frame
	print("Pistol reload smoke: PASS")
	quit()
