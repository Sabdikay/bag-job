extends SceneTree
## Smoke check for the restored Glock 19 sidearm, modules, travel state and body rig.

const SUPPRESSOR := HK416Model.Module.SUPPRESSOR
const FLASHLIGHT := HK416Model.Module.FLASHLIGHT

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: " + message)
	else:
		_failures += 1
		push_error("FAIL: " + message)


func _frames(count: int) -> void:
	for frame: int in count:
		await process_frame


func _choose(menu: WeaponModulesMenu, slot: String, choice: int) -> void:
	var button := menu.get_node("Overlay/" + slot) as Button
	if menu._selected_slot < 0 or menu._buttons[menu._selected_slot] != button:
		button.pressed.emit()
	var options := menu.get_node(^"Overlay/Picker/Content/Options")
	var option := options.get_child(choice) as Button
	_check(not option.disabled, "Option is available for " + slot)
	option.pressed.emit()


func _run() -> void:
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var room := current_scene as NetworkWorld
	room.play_offline()
	var player := room.get_node(^"TestPlayer") as CharacterBody3D
	var camera := player.get_node(^"Camera3D") as Camera3D
	var mount := camera.get_node(^"PistolMount") as PistolAim
	var stand := room.get_node(^"Props/GlockStand") as PistolPickup
	var weapon := stand.weapon as GlockWeapon
	_check(stand != null and weapon != null, "Greybox scene has GlockStand with GlockWeapon")
	_check(weapon.kind == PistolWeapon.Kind.GLOCK and weapon.display_name == "Glock 19"
		and weapon.pistol is CartoonPistol and weapon.profile.caliber == "9×19 mm",
		"Glock 19 uses CartoonPistol and its glock profile")
	player.set_physics_process(false)
	player.position = Vector3(0, 0, 6)
	_check(stand.interact(player) and player._pistol == weapon and weapon.get_parent() == mount,
		"GlockStand equips Glock 19 onto PistolMount")
	await _frames(3)
	_check(player._body_glock != null and player._body_glock.visible
		and not player._body_original_pistol.visible and not player._body_m1911.visible
		and player._body_pistol_aim.sidearm == null,
		"Third-person body displays Glock without disturbing other sidearms")

	var menu := preload("res://scenes/ui/weapon_modules.tscn").instantiate() as WeaponModulesMenu
	player.add_child(menu)
	menu.module_selected.connect(player._request_weapon_module)
	menu.visibility_changed.connect(func() -> void: mount.inspecting_weapon = menu.visible)
	menu.open(weapon, camera, room.get_node(^"HUD") as CanvasLayer)
	_check(menu.has_node(^"Overlay/Muzzle") and menu.has_node(^"Overlay/Side")
		and not menu.has_node(^"Overlay/Optic") and not menu.has_node(^"Overlay/Magazine"),
		"WeaponModulesMenu shows only Suppressor and Flashlight slots for Glock")
	_choose(menu, "Muzzle", 1)
	_choose(menu, "Side", 1)
	var light := weapon.get_node(^"Recoil/InspectionMounts/Side/UnderbarrelFlashlight/Light") as SpotLight3D
	var body_light := player._body_glock.get_node(^"UnderbarrelFlashlight/Light") as SpotLight3D
	var body_sup := player._body_glock.get_node(^"Suppressor") as Node3D
	_check(weapon.get_module_mask() == (SUPPRESSOR | FLASHLIGHT)
		and weapon.shot_audio.bus == &"SuppressedShots"
		and is_equal_approx(weapon.get_shot_noise_scale(), PistolWeapon.SUPPRESSED_NOISE_SCALE)
		and body_sup.visible and player._body_glock.get_node(^"UnderbarrelFlashlight").visible,
		"Suppressor and Flashlight sync to both weapon and third-person body")
	_check(light.is_visible_in_tree() and not body_light.is_visible_in_tree(),
		"Underbarrel flashlight projects from first-person Glock only")
	menu.close()

	weapon.shot_audio.stream = null
	var ammo_before := weapon.pistol.ammo
	weapon.pull_trigger()
	await create_timer(0.12).timeout
	await _frames(2)
	weapon.release_trigger()
	_check(weapon.pistol.ammo == ammo_before - 1, "Suppressed Glock fires cleanly and consumes one round")
	var saved := weapon.capture_travel_state()
	player.server_set_weapon_module(FLASHLIGHT, false)
	_check(weapon.get_module_mask() == SUPPRESSOR and not light.is_visible_in_tree(),
		"Disabling Flashlight hides the beam and clears body flashlight")
	weapon.restore_travel_state(saved)
	_check(weapon.get_module_mask() == (SUPPRESSOR | FLASHLIGHT) and light.is_visible_in_tree(),
		"Travel state restores Glock module mask")
	await _check_suppressed_reload(player, weapon, body_sup)
	await _check_burst(player, weapon)

	player.server_set_weapon_module(SUPPRESSOR, false)
	_check(weapon.shot_audio.bus == &"SFX" and weapon.get_shot_noise_scale() == 1.0,
		"Removing suppressor restores unsuppressed Glock audio and noise scale")
	stand.reset_pickup()
	_check(weapon.get_parent() == stand and weapon.get_module_mask() == 0
		and not weapon.capture_travel_state().alternate_fire,
		"Resetting GlockStand returns the stock Glock in semi-auto")
	room.queue_free()
	await process_frame
	await process_frame
	print("Glock smoke: %s" % ("PASS" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)


func _check_suppressed_reload(player: CharacterBody3D, weapon: GlockWeapon, body_sup: Node3D) -> void:
	await _frames(18) # Let the draw and preceding shot finish.
	var view_mount := weapon._suppressor.get_node(^"MuzzleMount") as Node3D
	var body_mount := body_sup.get_node(^"MuzzleMount") as Node3D
	var body_action := player._body_glock.get_node(^"CartoonPistol") as CartoonPistol
	var view_rig := weapon.pistol.find_child("Skeleton3D", true, false) as Skeleton3D
	var body_rig := body_action.find_child("Skeleton3D", true, false) as Skeleton3D
	var view_barrel := view_rig.find_bone(&"Barrel")
	var body_barrel := body_rig.find_bone(&"Barrel")
	var view_pose := view_rig.get_bone_global_pose(view_barrel)
	var body_pose := body_rig.get_bone_global_pose(body_barrel)
	var view_mount_rest := (view_rig.global_transform * view_pose).affine_inverse() * view_mount.global_transform
	var body_mount_rest := (body_rig.global_transform * body_pose).affine_inverse() * body_mount.global_transform
	_check(view_mount.global_transform.is_equal_approx(weapon.pistol.muzzle.global_transform)
		and body_mount.global_transform.is_equal_approx(body_action.muzzle.global_transform)
		and weapon.get_view_muzzle() == view_mount.get_node(^"Tip"),
		"The suppressor points forward from the muzzle in both views")
	player.server_reload_weapon()
	var view_attached := true
	var body_attached := true
	var barrel_motion := 0.0
	for frame in 96:
		await process_frame
		var current_view := view_rig.get_bone_global_pose(view_barrel)
		var current_body := body_rig.get_bone_global_pose(body_barrel)
		barrel_motion = maxf(barrel_motion, current_view.origin.distance_to(view_pose.origin))
		view_attached = view_attached and view_mount.is_visible_in_tree() and view_mount.global_transform.is_equal_approx(
			view_rig.global_transform * current_view * view_mount_rest)
		body_attached = body_attached and body_mount.is_visible_in_tree() and body_mount.global_transform.is_equal_approx(
			body_rig.global_transform * current_body * body_mount_rest)
	_check(view_attached and body_attached and barrel_motion > 0.02 and weapon.pistol.ammo == weapon.pistol.magazine_size,
		"The suppressor stays seated on the moving barrel throughout the reload in both views")


func _check_burst(player: CharacterBody3D, weapon: GlockWeapon) -> void:
	# Use the actual input path once the pickup's weapon draw has finished.
	await _frames(18)
	var settings := root.get_node(^"GameSettings")
	var original_gesture: int = settings.taunt_hands
	var original_key: int = settings.taunt_key
	settings.taunt_hands = 2
	settings.taunt_key = KEY_F
	settings.apply_input_mapping()
	var fire_mode_key := InputEventKey.new()
	fire_mode_key.physical_keycode = KEY_F
	fire_mode_key.pressed = true
	player._unhandled_input(fire_mode_key)
	var saved := weapon.capture_travel_state()
	_check(saved.alternate_fire and player._interaction_message == "BURST", "F selects and displays BURST")
	var shot_ticks: Array[int] = []
	var on_shot := func(_origin: Vector3) -> void: shot_ticks.append(Engine.get_physics_frames())
	weapon.shot_fired.connect(on_shot)
	player._handle_captured_fire_press()
	await _frames(22)
	_check(shot_ticks.size() == 3 and weapon.pistol.ammo == saved.ammo - 3
		and shot_ticks[1] - shot_ticks[0] in [7, 8] and shot_ticks[2] - shot_ticks[1] in [7, 8],
		"A burst fires exactly three separate shots at the authored cadence")
	_check(weapon._burst_shot_audio.bus == &"SuppressedShots" and weapon.motion.aim_recoil.y > 0.06,
		"The three shots build recoil and use the suppressed burst audio bus")
	await _frames(25)
	player._handle_fire_release()
	_check(shot_ticks.size() == 3, "Holding the trigger does not start a second burst")

	settings.taunt_hands = 3
	fire_mode_key.shift_pressed = true
	player._unhandled_input(fire_mode_key)
	_check(not weapon.capture_travel_state().alternate_fire and player._interaction_message == "SEMI",
		"Shift+F switches to SEMI with smoking assigned to F")
	weapon.restore_travel_state(saved)
	_check(weapon.capture_travel_state().alternate_fire, "Travel state restores the selected burst mode")
	weapon.pistol.ammo = 2
	shot_ticks.clear()
	player._handle_captured_fire_press()
	player._handle_fire_release()
	await _frames(28)
	_check(shot_ticks.size() == 2 and weapon.pistol.ammo == 0, "A short magazine fires only the remaining rounds")
	weapon.shot_fired.disconnect(on_shot)
	settings.taunt_hands = original_gesture
	settings.taunt_key = original_key
	settings.apply_input_mapping()
