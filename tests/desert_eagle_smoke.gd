extends SceneTree
## Run with --headless --fixed-fps 60 --path . --script res://tests/desert_eagle_smoke.gd.

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	var room := current_scene as NetworkWorld
	room.play_offline()
	var player := room.get_node("TestPlayer") as CharacterBody3D
	var pickup := room.get_node("Props/WeaponWall/DesertEaglePickup") as PistolPickup
	_check(pickup.interact(player), "Desert Eagle equips from the rack")
	var gun := pickup.weapon
	var action := gun.pistol
	_check(player._pistol == gun and player._body_desert_eagle.visible,
		"The equipped sidearm uses the Desert Eagle body and view")
	_check(gun.kind == PistolWeapon.Kind.DESERT_EAGLE and gun.profile.weapon_id == &"desert_eagle"
		and gun.profile.caliber == ".50 AE" and action.ammo == 7, "The Desert Eagle uses its own firing profile and magazine")

	var model := action.get_node("Model") as Node3D
	var slide := model.get_node("Slide") as Node3D
	var barrel := model.get_node("Barrel") as Node3D
	var magazine := model.get_node("Magazine") as Node3D
	var camera := player.get_node("Camera3D") as Camera3D
	var mount := player.pistol_mount as PistolAim
	_check_inspection(room, gun, camera)
	player.set_process(false)
	for frame in 32:
		mount.update_pose(1.0 / 60.0, true, false)
	for marker: Node3D in [barrel.get_node("FrontSightLine"), slide.get_node("RearSightLine")]:
		var point := camera.to_local(marker.global_position)
		_check(Vector2(point.x, point.y).length() < 0.001, "%s centers on the camera axis" % marker.name)
	gun.shot_audio.stream = null
	gun.cocking_audio.stream = null
	gun.loading_audio.stream = null
	var hands := player._pistol_hands as PistolHands
	for frame in 40:
		mount.update_pose(1.0 / 60.0, false, false)
	var wrist_rest := camera.to_local(gun.right_hand_grip.global_position)
	var flash := action.get_node("Muzzle/Flash/Burst") as Node3D
	var flash_seen := false
	var cycle_seen := false
	var barrel_rest := barrel.position
	var peak_pitch := 0.0
	var peak_travel := Vector3.ZERO
	gun.pull_trigger()
	for frame in 16:
		await process_frame
		mount.update_pose(1.0 / 60.0, false, false)
		hands.follow(gun)
		peak_pitch = maxf(peak_pitch, rad_to_deg(gun.motion.basis.get_euler().x))
		peak_travel = peak_travel.max(camera.to_local(gun.right_hand_grip.global_position) - wrist_rest)
		flash_seen = flash_seen or flash.visible
		cycle_seen = cycle_seen or slide.position.z > 0.020
	gun.release_trigger()
	_check(action.ammo == 6 and flash_seen and cycle_seen and barrel.position.is_equal_approx(barrel_rest),
		"A shot consumes one round, flashes and cycles the slide around the fixed barrel")
	_check(room.get_node_or_null("PistolShellCasing") is RigidBody3D, "A shot ejects a physical casing")
	_check(peak_pitch > 20.0 and peak_travel.y > 0.035 and peak_travel.z > 0.10,
		"Hip recoil lifts the muzzle by %.1f degrees and throws the firing hand up %.1f cm and back %.1f cm"
		% [peak_pitch, peak_travel.y * 100.0, peak_travel.z * 100.0])
	for frame in 24:
		mount.update_pose(1.0 / 60.0, false, false)
	_check(camera.to_local(gun.right_hand_grip.global_position).distance_to(wrist_rest) < 0.004,
		"The wrist returns to the resting grip after the kick")

	var magazine_rest := magazine.position
	action.ammo = 0
	gun.reload()
	_check(action.anim.current_animation == &"ReloadEmpty", "An empty magazine selects the slide-rack reload")
	var magazine_removed := false
	var slide_racked := false
	var support_tracks_magazine := false
	for frame in 95:
		await process_frame
		if not action.is_reloading():
			continue
		hands.follow(gun)
		if magazine.visible and magazine.position.distance_to(magazine_rest) > 0.080:
			magazine_removed = true
			support_tracks_magazine = hands._left_ik.target.origin.distance_to(gun.get_reload_hand_target().origin) < 0.005
		slide_racked = slide_racked or slide.position.z > 0.020
	_check(magazine_removed and support_tracks_magazine and slide_racked,
		"The support hand follows magazine removal and the empty reload racks the slide")
	_check(action.ammo == 7 and magazine.position.distance_to(magazine_rest) < 0.001, "Reload seats a full magazine")
	room.queue_free()
	await process_frame
	print("Desert Eagle smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_inspection(room: NetworkWorld, gun: PistolWeapon, camera: Camera3D) -> void:
	var hud := room.get_node(^"HUD") as CanvasLayer
	var menu := preload("res://scenes/ui/weapon_modules.tscn").instantiate() as WeaponModulesMenu
	room.add_child(menu)
	var beretta := room.get_node(^"Props/WeaponWall/PistolPickup") as PistolPickup
	menu.open(beretta.weapon, camera, hud)
	_check(menu.has_node(^"Overlay/Optic"), "The Beretta still shows attachment slots")
	menu.close()
	menu.open(gun, camera, hud)
	var title := menu.get_node(^"Overlay/Title") as Label
	var picker := menu.get_node(^"Overlay/Picker") as Control
	_check(menu.visible and menu.weapon == gun and title.text == "Осмотр оружия" and not hud.visible,
		"Desert Eagle opens in inspection mode")
	_check(menu._buttons.is_empty() and not picker.visible and not gun.has_node(^"Recoil/InspectionMounts"),
		"Desert Eagle has no attachment slots, even after inspecting a weapon with modules")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_T
	key.device = InputMap.action_get_events(&"weapon_modules")[0].device
	key.pressed = true
	menu._input(key)
	_check(not menu.visible and hud.visible, "T closes inspection and restores the HUD")
	menu.queue_free()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
