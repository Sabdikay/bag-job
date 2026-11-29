extends SceneTree
## Run at --fixed-fps 60. Add -- --capture with a renderer for review images.

const REPORT := "res://reports/scar_l/"
const STEP := 1.0 / 60.0
const PICKUP := ^"Props/WeaponWall/SCARLPickup"
const Module := HK416Model.Module
const REVIEW_LOADOUT := Module.SCOPE_2X | Module.SUPPRESSOR | Module.ANGLED_GRIP | Module.FLASHLIGHT

var _failures := 0
var _capture := false
var _player: CharacterBody3D
var _weapon: SCARLWeapon
var _mount: PistolAim


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	if _capture:
		root.size = Vector2i(1440, 810)
		root.scaling_3d_scale = 1.0
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT))
		await _studio()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	var room := current_scene as NetworkWorld
	room.play_offline()
	_player = room.get_node(^"TestPlayer") as CharacterBody3D
	_player.set_physics_process(false)
	_player.set_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var camera := _player.get_node(^"Camera3D") as Camera3D
	_mount = camera.get_node(^"PistolMount") as PistolAim
	var pickup := room.get_node(PICKUP) as PistolPickup
	_weapon = pickup.weapon as SCARLWeapon
	var model := _weapon.model as SCARLModel
	var upper := model.get_node(^"Model/UpperReceiver") as MeshInstance3D
	_check(upper.get_aabb().size.x >= 0.08 and upper.get_aabb().size.z > 0.48,
		"Imported receiver includes full depth, rail teeth and extended handguard")
	_check(model.get_node(^"Mounts").get_child_count() == 7 and model.magazine.name == &"MagazinePivot",
		"Replaceable components and mount markers exist")
	_check(room._weapon_stands.has(pickup), "Safehouse registers the SCAR-H pickup")
	_check(_weapon.display_name == "FN SCAR-H" and _weapon.profile.caliber == "7.62×51 mm NATO (.308)"
		and _weapon.profile.base_damage == 60.0 and _weapon.profile.armor_penetration == 85.0
		and _weapon.profile.armor_damage == 28.0 and _weapon.shot_range == 120.0, "SCAR-H uses its .308 damage profile")
	if _capture:
		room.get_node(^"HUD").hide()
		var rack := pickup.get_parent() as Node3D
		_player.global_position = rack.global_position + Vector3(0, -1.46, 2.20)
		camera.look_at(rack.global_position + Vector3.DOWN * 0.18)
		await _photo("rack")
	var target := pickup.global_position
	_player.global_position = Vector3(target.x, 0, target.z + 1.32)
	camera.look_at(target)
	await physics_frame
	var ray := camera.get_node(^"InteractionRay") as RayCast3D
	ray.force_raycast_update()
	_check(ray.get_collider() == pickup, "Bottom rifle bay can be targeted with the interaction ray")
	_player._request_interaction()
	_check(pickup.taken and _player._pistol == _weapon and _weapon.profile.weapon_id == &"scar_l", "E equips SCAR-H")
	if not pickup.taken:
		quit(1)
		return
	_player.global_position = Vector3(2.2, 0, 6.0)
	_player.rotation = Vector3.ZERO
	camera.rotation = Vector3.ZERO
	var full := _weapon.get_magazine_capacity()
	_check(full == 20 and _weapon.model.view_pose.origin.y < -0.25, "Draw starts lowered with a loaded 20-round magazine")
	_weapon.pull_trigger()
	await _pose(false, 4)
	_weapon.release_trigger()
	_check(_weapon.ammo == full and not _weapon.can_enter_ads(), "Draw gates firing and ADS")
	await _pose(false, 25)
	_check(_weapon.can_enter_ads(), "Draw finishes at the ready position")
	await _check_wrists(false, "hip")
	await _photo("hip")
	await _pose(true, 3)
	_check(_weapon.motion.ads_weight > 0.05 and _weapon.motion.ads_weight < 0.9, "ADS blends into the sight line")
	await _pose(true, 56)
	var rear := camera.to_local(_weapon.iron_sight.global_position)
	var front := camera.to_local((model.get_node(^"FrontSightPost") as Marker3D).global_position)
	var stock := camera.to_local(_weapon.motion.to_global(_weapon.motion.stock_rear_point))
	_check(Vector2(rear.x, rear.y).length() < 0.002 and Vector2(front.x, front.y).length() < 0.002
		and front.z < rear.z and stock.z < -camera.near - 0.025, "Front post and aperture align with stock clearance")
	await _check_wrists(true, "ADS")
	await _photo("ads")
	await _pose(false, 48)
	var rest := _weapon.motion.position
	for frame in 5:
		_mount.record_camera_turn(Vector2(0.09, -0.022))
		await _pose(false, 1)
	var swayed := _weapon.motion.position.distance_to(rest)
	await _pose(false, 45)
	var settled := _weapon.motion.position.distance_to(rest)
	_check(swayed > 0.003 and settled < swayed * 0.2,
		"Turn sway deflects and returns to rest (%.4f to %.4f m)" % [swayed, settled])
	var bolt_home := model.bolt.position
	_weapon.pull_trigger()
	await _pose(false, 2)
	_weapon.release_trigger()
	_check(_weapon.ammo == full - 1 and model.bolt.position.z > bolt_home.z and _weapon.shot_audio.playing,
		"A shot consumes one round, cycles the bolt and plays the firing sound")
	_check(_weapon.motion.get_recoil_translation().z > 0.004, "Firing moves the viewmodel rearward")
	await _pose(false, 15)
	_check(model.bolt.position.is_equal_approx(bolt_home), "Bolt returns after the recoil impulse")
	var burst_frames: Array[int] = []
	_weapon.shot_fired.connect(func(_origin: Vector3) -> void: burst_frames.append(Engine.get_physics_frames()))
	_weapon.toggle_automatic()
	_weapon.pull_trigger()
	await _pose(false, 14)
	_weapon.release_trigger()
	var burst_ammo := _weapon.ammo
	await _pose(false, 9)
	_check(_weapon.rounds_per_minute == 600 and burst_frames.size() == 3 and burst_frames[2] - burst_frames[0] == 12
		and burst_ammo == full - 4 and _weapon.ammo == burst_ammo, "Automatic fire runs at 600 rounds per minute and stops on release")
	var magazine_home := model.magazine.position
	_weapon.reload()
	await _pose(false, 15)
	_check(model.magazine.position.y < magazine_home.y - 0.04 and _weapon.get_reload_hand_weight() > 0.8,
		"Support hand follows the magazine out of its well")
	await _check_wrists(false, "magazine extraction")
	await _photo("reload-out")
	await _pose(false, 5)
	_check(not model.magazine.visible and _weapon.ammo == burst_ammo, "Removed magazine clears the view before refill")
	await _pose(false, 10)
	_check(model.magazine.visible and model.magazine.position.x < magazine_home.x, "Replacement enters from the support side")
	await _photo("reload-in")
	await _pose(false, 20)
	_check(_weapon.ammo == full and model.magazine.position.is_equal_approx(magazine_home), "Reload restores capacity and seats the magazine")
	await _check_modules(camera, model)
	var previous := room.get_node(^"Props/WeaponWall/HK416Pickup") as PistolPickup
	_check(previous.interact(_player) and _player._pistol == _weapon, "Weapon switch waits for SCAR-H stow")
	await _pose(false, 7)
	_check(_weapon.model.view_pose.origin.y < -0.04 and not _weapon.can_enter_ads(), "Stow lowers the rifle and gates ADS")
	await _pose(false, 13)
	_check(_player._pistol == previous.weapon and not _weapon.is_visible_in_tree(), "Stow completes the switch to HK416")
	_player.server_select_quick_slot(1)
	_check(_player._pistol == _weapon and _weapon.ammo == full and _weapon.automatic and _weapon.get_module_mask() == REVIEW_LOADOUT,
		"Primary slot cycles back and preserves ammunition, fire mode and attachments")
	await _pose(false, 22)
	_check(room.restart_round(), "Round reset succeeds")
	await process_frame
	await process_frame
	var restored := room.get_node(PICKUP) as PistolPickup
	_check(not restored.taken and restored.weapon.is_visible_in_tree() and restored.weapon.get_module_mask() == 0,
		"Round reset restores the stock SCAR-H to the rack")
	room.queue_free()
	await process_frame
	if _capture:
		for frame in 4:
			await RenderingServer.frame_post_draw
	print("SCAR-H smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_modules(camera: Camera3D, model: SCARLModel) -> void:
	_check(_weapon.get_available_modules() == (HK416Model.ALL_MODULES & ~Module.EXTENDED_MAGAZINE)
		and _weapon.get_module_mask() == 0, "The 13 compatible attachments are available with the stock configuration selected")
	var menu: WeaponModulesMenu
	if DisplayServer.get_name() == "headless":
		menu = preload("res://scenes/ui/weapon_modules.tscn").instantiate() as WeaponModulesMenu
		_player.add_child(menu)
		menu.module_selected.connect(_player._request_weapon_module)
		menu.open(_weapon, camera, null)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var event := InputEventAction.new()
		event.action = &"weapon_modules"
		event.pressed = true
		_player._unhandled_input(event)
		menu = _player._module_menu as WeaponModulesMenu
	_check(menu != null and menu.visible and menu._buttons.filter(func(button: Button) -> bool: return button.visible).size() == 4,
		"The menu shows only the four configurable SCAR-H slots")
	if menu != null:
		menu._toggle_picker(1)
		var option := menu._options.get_child(1) as Button
		if not option.disabled:
			option.pressed.emit()
		_check(_weapon.get_module_mask() == Module.HOLOGRAPHIC, "The attachment picker installs the holographic sight")
		await _pose(false, 18)
		await _photo("modules-menu")
		menu.close()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var body := _player._body_scar_l_model as SCARLModel
	var optics := {
		Module.HOLOGRAPHIC: ^"MountParts/HolographicSight", Module.REFLEX: ^"ReflexSight",
		Module.ACOG: ^"ACOG", Module.SCOPE_2X: ^"Scope2X",
	}
	for flag: int in optics:
		_player._request_weapon_module(flag, true)
		var optic: NodePath = optics[flag]
		_check((model.module_mask & HK416Model.OPTICS) == flag and model.get_node(optic).visible
			and body.get_node(optic).visible and not model.get_node(^"Model/FrontSight").visible,
			"%s replaces the iron sights in both views" % optic.get_concatenated_names())
		await _pose(true, 50)
		var sight := camera.to_local(_weapon.iron_sight.global_position)
		_check(Vector2(sight.x, sight.y).length() < 0.003, "%s aligns in ADS" % optic.get_concatenated_names())
		if flag == Module.ACOG or flag == Module.SCOPE_2X:
			var scope := _weapon.get_magnified_sight()
			_check(scope != null and scope.is_processing() and scope.magnification == (4.0 if flag == Module.ACOG else 2.0),
				"Magnified view activates for %s" % optic.get_concatenated_names())
			if flag == Module.SCOPE_2X:
				await _photo("modules-2x")
	await _pose(false, 42)
	var muzzles := {
		Module.MUZZLE_BRAKE: ^"MuzzleBrake", Module.COMPENSATOR: ^"Compensator",
		Module.FLASH_HIDER: ^"FlashHider", Module.SUPPRESSOR: ^"Suppressor",
	}
	for flag: int in muzzles:
		_player._request_weapon_module(flag, true)
		var device := model.get_node(muzzles[flag]) as Node3D
		_check((model.module_mask & HK416Model.MUZZLES) == flag and device.visible
			and not model.get_node(^"Model/MuzzleDevice").visible
			and _weapon.get_view_muzzle().global_position.is_equal_approx(device.get_node(^"Tip").global_position),
			"%s replaces the stock device and moves the muzzle marker" % device.name)
	_check(_weapon.shot_audio.bus == &"SuppressedShots" and _weapon.get_shot_noise_scale() < 1.0,
		"Suppressor applies the shared audio and noise rules")
	var grips := {
		Module.FOREGRIP: ^"VerticalGripPose", Module.HAND_STOP: ^"HandStopPose", Module.ANGLED_GRIP: ^"AngledGripPose",
	}
	for flag: int in grips:
		_player._request_weapon_module(flag, true)
		_check((model.module_mask & HK416Model.GRIPS) == flag and
			_weapon.left_hand_grip.transform.is_equal_approx(model.get_node(grips[flag]).transform),
			"%s changes the support-hand target" % grips[flag])
		await _check_wrists(false, str(grips[flag]))
	_check(_weapon.motion.recoil_scale.x < 1.0, "Angled grip applies the shared recoil modifier")
	_player._request_weapon_module(Module.LASER, true)
	await _pose(false, 2)
	var projector := model.get_node(^"SideLaser/Projector") as RayCast3D
	_check(projector.is_physics_processing() and projector.get_node(^"Beam").visible, "Laser projects from the left rail")
	_player._request_weapon_module(Module.FLASHLIGHT, true)
	_check(not projector.is_physics_processing() and model.get_node(^"SideFlashlight/Light").is_visible_in_tree(),
		"Flashlight projects from the right rail and replaces the laser")
	_player.server_set_weapon_module(Module.EXTENDED_MAGAZINE, true)
	_check(_weapon.get_module_mask() == REVIEW_LOADOUT, "Host rejects the extended magazine request")
	var previous := PistolWeapon.TravelState.new(_weapon.kind, 40, true)
	previous.module_mask = REVIEW_LOADOUT | Module.EXTENDED_MAGAZINE
	_weapon.restore_travel_state(previous)
	_check(_weapon.get_magazine_capacity() == 20 and _weapon.ammo == 20 and _weapon.get_module_mask() == REVIEW_LOADOUT
		and model.magazine.get_node(^"Magazine").visible, "Previous loadouts restore the stock magazine and keep compatible attachments")


func _pose(ads: bool, count: int) -> void:
	for i in count:
		_mount.update_pose(STEP, ads, false, _weapon.get_reload_hand_weight())
		var hands := _player._pistol_hands as PistolHands
		if _player._pistol == _weapon and hands != null:
			hands.follow(_weapon)
		await process_frame


func _photo(name: String) -> void:
	if _capture:
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(REPORT + name + ".png") == OK, "Captured " + name)


func _check_wrists(ads: bool, label: String) -> void:
	var hands := _player._pistol_hands as PistolHands
	var skeleton := hands._skeleton
	var errors: Array[float] = []
	var thumb_positions: Array[Vector3] = []
	skeleton.skeleton_updated.connect(func() -> void:
		var support := _weapon.left_hand_grip.global_position.lerp(
			_weapon.get_reload_hand_target().origin, _weapon.get_reload_hand_weight())
		var right := skeleton.get_bone_global_pose(skeleton.find_bone(&"RightHand"))
		var left := skeleton.get_bone_global_pose(skeleton.find_bone(&"LeftHand"))
		errors.append(skeleton.to_global(right.origin).distance_to(_weapon.right_hand_grip.global_position))
		errors.append(skeleton.to_global(left.origin).distance_to(support))
		var thumb := skeleton.get_bone_global_pose(skeleton.find_bone(&"RightThumbProximal"))
		thumb_positions.append(_weapon.model.to_local(skeleton.to_global(thumb.origin)))
	, CONNECT_ONE_SHOT)
	await _pose(ads, 2)
	_check(errors.size() == 2 and errors.max() < 0.024, "Wrists track %s (%s m)" % [label, errors])
	_check(thumb_positions.size() == 1 and thumb_positions[0].y < 0.017 and thumb_positions[0].z > 0.076,
		"Trigger thumb wraps behind the grip and clears the receiver in %s" % label)


func _studio() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var model := preload("res://assets/weapons/scar_l/scar_l.tscn").instantiate() as SCARLModel
	stage.add_child(model)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#2e343b")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#dbdeeb")
	environment.ambient_light_energy = 0.85
	world.environment = environment
	stage.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -55, 0)
	light.light_energy = 1.5
	stage.add_child(light)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-30, 120, 0)
	rim.light_energy = 0.9
	stage.add_child(rim)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.66
	stage.add_child(camera)
	camera.position = Vector3(-1.6, 0.17, -0.20)
	camera.look_at(Vector3(0, 0.040, -0.073))
	camera.make_current()
	await process_frame
	await _photo("profile")
	camera.position = Vector3(-1.65, 0.80, 0.87)
	camera.look_at(Vector3(0, 0.035, -0.071))
	await process_frame
	await _photo("three-quarter")
	model.set_modules(REVIEW_LOADOUT)
	camera.position = Vector3(1.75, 0.68, 0.43)
	camera.look_at(Vector3(0, 0.035, -0.132))
	await process_frame
	await _photo("modules-loadout")
	stage.queue_free()
	await process_frame


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		_failures += 1
		push_error(label)
