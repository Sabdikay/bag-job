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
	await _frames(8)
	weapon.release_trigger()
	_check(weapon.pistol.ammo == ammo_before - 1, "Suppressed Glock fires cleanly and consumes one round")
	var saved := weapon.capture_travel_state()
	player.server_set_weapon_module(FLASHLIGHT, false)
	_check(weapon.get_module_mask() == SUPPRESSOR and not light.is_visible_in_tree(),
		"Disabling Flashlight hides the beam and clears body flashlight")
	weapon.restore_travel_state(saved)
	_check(weapon.get_module_mask() == (SUPPRESSOR | FLASHLIGHT) and light.is_visible_in_tree(),
		"Travel state restores Glock module mask")

	player.server_set_weapon_module(SUPPRESSOR, false)
	_check(weapon.shot_audio.bus == &"SFX" and weapon.get_shot_noise_scale() == 1.0,
		"Removing suppressor restores unsuppressed Glock audio and noise scale")
	stand.reset_pickup()
	_check(weapon.get_parent() == stand and weapon.get_module_mask() == 0,
		"Resetting GlockStand returns Glock cleanly without modules")
	room.queue_free()
	await process_frame
	await process_frame
	print("Glock smoke: %s" % ("PASS" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)
