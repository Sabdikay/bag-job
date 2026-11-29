extends SceneTree
## Run at --fixed-fps 60. Add -- --capture in Forward+ to review the reticle.

const REPORT := "res://reports/beretta-reflex/"
const REFLEX := HK416Model.Module.REFLEX
const SUPPRESSOR := HK416Model.Module.SUPPRESSOR
const FIRST_PERSON := PlayerViewLayers.FIRST_PERSON

var _failures := 0
var _capture := false
var _headless := false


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


func _ads_frames(player: CharacterBody3D, mount: PistolAim, camera: Camera3D, beretta: BerettaWeapon, count: int) -> void:
	for frame in count:
		await process_frame
		if _headless:
			mount.update_pose(1.0 / 60.0, true)
			player._apply_camera_pose(player._look_pitch)
			beretta.update_view_sight(camera, false)


func _photo(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(REPORT + name + ".png") == OK, "Capture " + name)
	return image


func _run() -> void:
	_headless = DisplayServer.get_name() == "headless"
	_capture = "--capture" in OS.get_cmdline_user_args() and not _headless
	if _capture:
		root.size = Vector2i(1440, 810)
		root.scaling_3d_scale = 1.0
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT))
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var room := current_scene as NetworkWorld
	room.play_offline()
	var player := room.get_node("TestPlayer") as CharacterBody3D
	var camera := player.get_node("Camera3D") as Camera3D
	var mount := camera.get_node("PistolMount") as PistolAim
	var pickup := room.get_node("Props/WeaponWall/PistolPickup") as PistolPickup
	var beretta := pickup.weapon as BerettaWeapon
	var action := beretta.pistol as ModularSidearmAction
	var slide := beretta.pistol.get_node(^"Model/Slide") as Node3D
	var module := slide.get_node(^"ReflexSight") as ReflexSight
	var lens := module.get_node(^"Lens") as MeshInstance3D
	player.set_physics_process(false)
	player.position = Vector3(0, 0, 6)
	_check(pickup.interact(player) and not module.visible, "Rack equips the stock Beretta")
	_check(module.get_node(^"MountingBase") is MeshInstance3D and module.get_node(^"Housing") is MeshInstance3D
		and lens.material_override is ShaderMaterial and lens.layers == FIRST_PERSON,
		"Slide carries a separate base, housing and first-person glass")
	player.server_set_weapon_module(HK416Model.Module.FLASH_HIDER, true)
	_check(beretta.get_module_mask() == 0, "The host rejects incompatible modules")

	var menu: WeaponModulesMenu
	if _headless:
		menu = preload("res://scenes/ui/weapon_modules.tscn").instantiate() as WeaponModulesMenu
		player.add_child(menu)
		menu.module_selected.connect(player._request_weapon_module)
		menu.open(beretta, camera, null)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		for down: bool in [true, false]:
			var inspect := InputEventKey.new()
			inspect.physical_keycode = KEY_T
			inspect.keycode = KEY_T
			inspect.pressed = down
			root.push_input(inspect, true)
		await _frames(2)
		menu = player._module_menu
	_check(menu != null and menu.visible, "Inspect opens the weapon modules menu")
	if menu == null:
		quit(1)
		return
	(menu.get_node(^"Overlay/Optic") as Button).pressed.emit()
	var options := menu.get_node(^"Overlay/Picker/Content/Options")
	var iron_option := options.get_child(0) as Button
	var reflex_option := options.get_child(1) as Button
	_check(iron_option.button_pressed and not reflex_option.disabled, "Both sight options are available")
	reflex_option.pressed.emit()
	_check(module.visible and player._body_original_pistol.reflex.visible and action.ammo == 15,
		"Menu installs the module in both views without firing")
	if _capture:
		await _frames(30)
		await _photo("modules-menu")
	(menu.get_node(^"Overlay/Muzzle") as Button).pressed.emit()
	var suppressor_option := options.get_child(1) as Button
	_check(not suppressor_option.disabled, "The Beretta menu offers a suppressor")
	suppressor_option.pressed.emit()
	_check(beretta.get_module_mask() == (REFLEX | SUPPRESSOR) and action.suppressor.visible
		and player._body_original_pistol.suppressor.visible and action.ammo == 15,
		"The suppressor installs in both views and keeps the optic")
	_check(beretta.shot_audio.bus == &"SuppressedShots" and is_equal_approx(beretta.get_shot_noise_scale(), 0.4),
		"The suppressor uses the quiet audio bus and reduces NPC hearing range")
	_check(action.suppressor.get_parent() == action.get_node(^"Model/Barrel")
		and beretta.get_view_muzzle() == action.suppressed_tip
		and mount._muzzle_point.is_equal_approx(beretta.motion.to_local(action.suppressed_tip.global_position)),
		"The suppressor fits the barrel and its tip drives view-weapon obstruction")
	if _capture:
		await _frames(15)
		await _photo("suppressor-menu")
	menu.close()
	room.get_node(^"HUD").hide()
	await _frames(30)

	var hip := mount.position
	if _headless:
		player.set_process(false)
	Input.action_press(&"aim")
	await _ads_frames(player, mount, camera, beretta, 2)
	var first_step := hip.distance_to(mount.position)
	await _ads_frames(player, mount, camera, beretta, 55)
	_check(first_step > 0.001 and first_step < hip.distance_to(mount.position) * 0.5,
		"ADS blends from the hip pose")
	var rest := camera.to_local(beretta.get_ads_sight().global_position)
	_check(Vector2(rest.x, rest.y).length() < 0.0005 and rest.z < -0.3, "ADS puts the aperture on the camera axis")
	var aim := beretta._get_view_shot_direction(camera)
	_check((lens.get_instance_shader_parameter(&"shot_direction_world") as Vector3).is_equal_approx(aim),
		"The reticle receives the same direction as the first-person shot")
	if _capture:
		var image := await _photo("ads")
		var center := image.get_size() / 2
		var pixel := image.get_pixelv(center)
		_check(pixel.r > 0.75 and pixel.r > pixel.g + 0.4, "The center of the aperture renders a red dot")

	player.position.y = 30.0
	var target := StaticBody3D.new()
	var target_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.04, 0.04, 0.04)
	target_shape.shape = box
	target.add_child(target_shape)
	room.add_child(target)
	target.global_position = camera.global_position + aim * 8.0
	await physics_frame
	await physics_frame
	var shot := beretta._trace_shot(beretta.get_ballistic_transform(beretta.pistol.get_aim_transform()),
		camera.global_position, aim, player)
	_check(shot.get("collider") == target, "The sight axis hits a target in the game's shot and cover query")
	var cover := StaticBody3D.new()
	var cover_shape := CollisionShape3D.new()
	var thin_cover := BoxShape3D.new()
	thin_cover.size = Vector3(0.1, 0.025, 0.01)
	cover_shape.shape = thin_cover
	cover.add_child(cover_shape)
	room.add_child(cover)
	var stock_muzzle := action.muzzle.global_position
	cover.global_position = stock_muzzle.lerp(action.suppressed_tip.global_position, 0.65)
	await physics_frame
	await physics_frame
	var covered_shot := beretta._trace_shot(beretta.get_ballistic_transform(action.get_aim_transform()),
		camera.global_position, aim, player)
	_check(covered_shot.get("collider") == cover, "Cover crossing the suppressor catches the shot below the sight line")
	cover.queue_free()
	await physics_frame

	var slide_rest := slide.position
	var module_rest := module.transform
	var flash_during_shot: Array[bool] = []
	var muzzle_at_shot: Array[Vector3] = []
	action.fired.connect(func(shot_muzzle: Transform3D) -> void:
		flash_during_shot.append(action._flash.visible)
		muzzle_at_shot.append(shot_muzzle.origin))
	var tip_at_rest := action.suppressed_tip.global_position
	beretta.shot_audio.stream = null
	beretta.pull_trigger()
	await _ads_frames(player, mount, camera, beretta, 8)
	_check(beretta.pistol.ammo == 14 and beretta.motion.get_recoil_translation().z > 0.005
		and slide.position.z - slide_rest.z > 0.012 and module.transform.is_equal_approx(module_rest),
		"The module follows the slide and weapon recoil on a live shot")
	_check(flash_during_shot == [false] and muzzle_at_shot.size() == 1
		and muzzle_at_shot[0].distance_to(tip_at_rest) < 0.001,
		"The suppressed shot originates at the tip and skips the flash")
	await _ads_frames(player, mount, camera, beretta, 60)
	rest = camera.to_local(beretta.get_ads_sight().global_position)
	_check(Vector2(rest.x, rest.y).length() < 0.001, "The sight settles back onto the camera axis")
	Input.action_release(&"aim")
	player.set_process(true)
	beretta.pistol.ammo = 0
	beretta.reload()
	await _frames(66)
	_check(slide.position.z - slide_rest.z > 0.01 and module.transform.is_equal_approx(module_rest),
		"The empty reload moves the same slide-mounted sight")
	await _frames(24)

	var saved := beretta.capture_travel_state()
	_check(saved.module_mask == (REFLEX | SUPPRESSOR) and saved.ammo == 15, "Travel state captures both modules and ammunition")
	menu.open(beretta, camera, null)
	(menu.get_node(^"Overlay/Muzzle") as Button).pressed.emit()
	(options.get_child(0) as Button).pressed.emit()
	_check(beretta.get_module_mask() == REFLEX and not action.suppressor.visible
		and not player._body_original_pistol.suppressor.visible and beretta.shot_audio.bus == &"SFX"
		and is_equal_approx(beretta.get_shot_noise_scale(), 1.0) and beretta.get_view_muzzle() == action.muzzle,
		"Removing the suppressor restores the stock muzzle, sound and hearing range")
	action._on_flash(action.get_aim_transform())
	_check(action._flash.visible, "The stock flash is available again")
	(menu.get_node(^"Overlay/Optic") as Button).pressed.emit()
	(options.get_child(0) as Button).pressed.emit()
	_check(not module.visible and not player._body_original_pistol.reflex.visible
		and beretta.get_ads_sight() == beretta.iron_sight, "The menu restores the unchanged iron sights")
	menu.close()
	beretta.restore_travel_state(saved)
	_check(beretta.get_module_mask() == (REFLEX | SUPPRESSOR) and action.ammo == 15,
		"Restoring travel state reinstalls both modules")
	var aperture := beretta.get_ads_sight().position
	room.queue_free()
	await process_frame
	if _capture:
		await _studio(aperture)
	print("Beretta reflex smoke: ", "PASS" if _failures == 0 else "FAIL")
	quit(0 if _failures == 0 else 1)


func _studio(aperture: Vector3) -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	stage.position = Vector3(0, 30, 0)
	var assembly := preload("res://assets/weapons/beretta_92fs/beretta_action.tscn").instantiate() as ModularSidearmAction
	stage.add_child(assembly)
	var reflex := assembly.get_node(^"Model/Slide/ReflexSight") as ReflexSight
	reflex.show()
	var camera := Camera3D.new()
	var env := preload("res://lighting/studio_environment.tres").duplicate() as Environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#a4adb6")
	camera.environment = env
	camera.fov = 52.0
	camera.near = 0.005
	stage.add_child(camera)
	camera.make_current()
	for light_at: Vector3 in [Vector3(-0.6, 1.8, 1.5), Vector3(1.8, 0.5, -1.25)]:
		var lamp := DirectionalLight3D.new()
		stage.add_child(lamp)
		lamp.light_energy = 1.15
		lamp.look_at_from_position(stage.to_global(light_at), stage.global_position)
	var center := stage.to_global(Vector3(0, 0.037, -0.05))
	camera.look_at_from_position(center + Vector3(-0.195, 0.105, 0.102), center)
	await _frames(5)
	await _photo("beretta-three-quarter")
	assembly.set_modules(REFLEX | SUPPRESSOR)
	var muzzle_center := stage.to_global(Vector3(0, 0.045, -0.097))
	camera.look_at_from_position(muzzle_center + Vector3(-0.29, 0.15, -0.16), muzzle_center)
	await _frames(5)
	await _photo("beretta-suppressor")
	center = stage.to_global(aperture)
	camera.look_at_from_position(center + Vector3(-0.098, 0.042, 0.073), center)
	await _frames(4)
	await _photo("reflex-detail")
	# Translate the eye across the same fixed optic and hold the simulated shot
	# direction. The red point stays at screen center and moves across the pane.
	reflex.project_shot_direction(Vector3.FORWARD)
	for offset: float in [-0.008, 0.008]:
		camera.global_position = center + Vector3(offset, 0, 0.32)
		camera.global_basis = Basis.IDENTITY
		await _frames(4)
		var image := await _photo("parallax-left" if offset < 0.0 else "parallax-right")
		var pixel := image.get_pixelv(image.get_size() / 2)
		_check(pixel.r > 0.75 and pixel.r > pixel.g + 0.4, "Eye shift keeps the rendered point on the shot direction")
	stage.queue_free()
