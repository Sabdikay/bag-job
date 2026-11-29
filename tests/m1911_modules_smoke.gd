extends SceneTree
## Run at --fixed-fps 60. Add -- --capture in Forward+ for visual checks.

const SUPPRESSOR := HK416Model.Module.SUPPRESSOR
const FLASHLIGHT := HK416Model.Module.FLASHLIGHT
const LASER := HK416Model.Module.LASER
const EXTENDED := HK416Model.Module.EXTENDED_MAGAZINE
const REPORT := "res://reports/m1911-modules/"

var _failures := 0
var _capture := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		_failures += 1
		push_error(message)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _photo(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(REPORT + name + ".png") == OK, "Capture " + name)


func _choose(menu: WeaponModulesMenu, slot: String, choice: int) -> void:
	var button := menu.get_node("Overlay/" + slot) as Button
	if menu._selected_slot < 0 or menu._buttons[menu._selected_slot] != button:
		button.pressed.emit()
	var options := menu.get_node(^"Overlay/Picker/Content/Options")
	var option := options.get_child(choice) as Button
	_check(not option.disabled, "Option is available for " + slot)
	option.pressed.emit()


func _run() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	if _capture:
		root.size = Vector2i(1440, 810)
		root.scaling_3d_scale = 1.0
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT))
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var room := current_scene as NetworkWorld
	room.play_offline()
	var player := room.get_node(^"TestPlayer") as CharacterBody3D
	var camera := player.get_node(^"Camera3D") as Camera3D
	var mount := camera.get_node(^"PistolMount") as PistolAim
	var beretta_pickup := room.get_node(^"Props/WeaponWall/PistolPickup") as PistolPickup
	var colt_pickup := room.get_node(^"Props/WeaponWall/M1911Pickup") as PistolPickup
	var beretta := beretta_pickup.weapon
	var colt := colt_pickup.weapon as M1911Weapon
	var action := colt.pistol as ModularSidearmAction
	player.set_physics_process(false)
	player.position = Vector3(0, 0, 6)
	var menu := preload("res://scenes/ui/weapon_modules.tscn").instantiate() as WeaponModulesMenu
	player.add_child(menu)
	menu.module_selected.connect(player._request_weapon_module)
	menu.visibility_changed.connect(func() -> void: mount.inspecting_weapon = menu.visible)
	_check(beretta_pickup.interact(player), "The Beretta equips")
	menu.open(beretta, camera, null)
	_check(not menu.has_node(^"Overlay/Magazine") and menu.has_node(^"Overlay/Optic")
		and beretta.pistol.magazine_size == 15, "The Beretta keeps its optic slot and stock capacity")
	menu.close()
	_check(colt_pickup.interact(player), "The Colt equips")
	player.server_set_weapon_module(HK416Model.Module.REFLEX, true)
	menu.open(colt, camera, room.get_node(^"HUD") as CanvasLayer)
	_check(not menu.has_node(^"Overlay/Optic") and colt.get_module_mask() == 0
		and colt.get_ads_sight() == colt.iron_sight, "The Colt uses its iron sights without an optic slot")

	_choose(menu, "Muzzle", 1)
	_check(action.suppressor.visible and player._body_m1911.suppressor.visible
		and colt.shot_audio.bus == &"SuppressedShots" and colt.get_view_muzzle() == action.suppressed_tip
		and is_equal_approx(colt.get_shot_noise_scale(), 0.4), "The suppressor fits both Colt views and changes the shot effects")
	_choose(menu, "Side", 1)
	var light := action.flashlight.get_node(^"Light") as SpotLight3D
	_check(light.is_visible_in_tree() and not player._body_m1911.flashlight.get_node(^"Light").is_visible_in_tree(),
		"The Colt flashlight projects from its owner's weapon")
	_choose(menu, "Side", 2)
	var projector := action.laser.get_node(^"Projector") as RayCast3D
	_check(projector.is_physics_processing() and not light.is_visible_in_tree(),
		"The laser replaces the flashlight and shares the frame mount")

	action.ammo = 5
	_choose(menu, "Magazine", 1)
	var pivot := action.get_node(^"Model/Magazine") as Node3D
	var stock_magazine := pivot.get_node(^"StockMagazine") as MeshInstance3D
	_check(action.magazine_size == 10 and action.ammo == 5 and action.extended_magazine.visible
		and player._body_m1911.extended_magazine.visible and not stock_magazine.visible,
		"The extended magazine replaces the model and increases capacity without adding rounds")
	if _capture:
		await _frames(30)
		await _photo("colt-modules-menu")
	menu.close()

	var flash_at_shot: Array[bool] = []
	var slide := action.get_node(^"Model/Slide") as Node3D
	var sleeve := action.suppressor.get_node(^"MuzzleSleeve") as MeshInstance3D
	var tip_at_rest := action.to_local(action.suppressed_tip.global_position)
	action.fired.connect(func(_shot: Transform3D) -> void: flash_at_shot.append(colt.flash.visible))
	colt.shot_audio.stream = null
	colt.pull_trigger()
	await _frames(6)
	_check(slide.position.z > 0.045 and sleeve.is_visible_in_tree()
		and action.to_local(action.suppressed_tip.global_position).is_equal_approx(tip_at_rest),
		"The sleeve stays seated as the slide moves past the suppressor")
	await _frames(9)
	_check(flash_at_shot == [false] and action.ammo == 4, "The suppressed Colt fires once without a flash")
	var seated := pivot.position
	colt.reload()
	await _frames(23)
	_check(action.is_reloading() and action.ammo == 4 and action.extended_magazine.get_parent() == pivot
		and pivot.position.y < seated.y - 0.05 and colt.get_reload_hand_weight() > 0.85,
		"The existing reload moves the extended magazine and the support hand")
	await _frames(62)
	_check(action.ammo == 10 and not action.is_reloading() and pivot.position.is_equal_approx(seated),
		"Reload seats the extended magazine and fills its ten rounds")

	action.ammo = 9
	var saved := colt.capture_travel_state()
	colt.reload()
	await _frames(8)
	player.server_set_weapon_module(EXTENDED, false)
	_check(not action.is_reloading() and action.ammo == 7 and action.magazine_size == 7
		and stock_magazine.visible and not action.extended_magazine.visible,
		"Switching magazines cancels the pending reload and clamps rounds to stock capacity")
	colt.restore_travel_state(saved)
	_check(colt.get_module_mask() == (SUPPRESSOR | LASER | EXTENDED) and action.ammo == 9
		and action.magazine_size == 10, "Restoring a loaded Colt applies capacity before ammunition")
	player.server_set_weapon_module(SUPPRESSOR, false)
	_check(colt.shot_audio.bus == &"SFX" and colt.get_view_muzzle() == action.muzzle,
		"Removing the suppressor restores the factory muzzle and audio")
	colt_pickup.reset_pickup()
	_check(colt.get_parent() == colt_pickup and colt.get_module_mask() == 0
		and action.magazine_size == 7 and stock_magazine.visible,
		"Returning the Colt to its stand restores the factory loadout")
	room.queue_free()
	await process_frame
	if _capture:
		await _studio()
	print("M1911 modules smoke: ", "PASS" if _failures == 0 else "FAIL")
	quit(0 if _failures == 0 else 1)


func _studio() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var action := preload("res://assets/weapons/m1911/m1911_action.tscn").instantiate() as ModularSidearmAction
	stage.add_child(action)
	action.set_modules(SUPPRESSOR | FLASHLIGHT | EXTENDED)
	(action.flashlight.get_node(^"Light") as SpotLight3D).hide()
	var camera := Camera3D.new()
	var env := preload("res://lighting/studio_environment.tres").duplicate() as Environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#a4adb6")
	camera.environment = env
	camera.near = 0.005
	camera.fov = 51.0
	stage.add_child(camera)
	camera.make_current()
	for offset: Vector3 in [Vector3(-0.8, 1.3, -1.5), Vector3(0.75, 0.4, -0.7)]:
		var lamp := DirectionalLight3D.new()
		stage.add_child(lamp)
		lamp.light_energy = 1.12
		lamp.look_at_from_position(offset, Vector3.ZERO)
	var center := Vector3(0, 0.015, -0.136)
	camera.look_at_from_position(center + Vector3(-0.31, 0.1, -0.146), center)
	await _frames(6)
	await _photo("colt-suppressor-flashlight-magazine")
	action.set_modules(LASER | EXTENDED)
	var projector := action.laser.get_node(^"Projector") as RayCast3D
	projector.set_physics_process(false)
	center = Vector3(0, 0.005, -0.06)
	camera.look_at_from_position(center + Vector3(-0.19, 0.05, -0.148), center)
	await _frames(6)
	await _photo("colt-laser-magazine")
	stage.queue_free()
