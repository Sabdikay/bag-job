extends SceneTree
## Add -- --capture with a renderer for screenshots in reports/remington_870/.

const Action := Remington870Model.Action
const RACK := ^"Props/ShotgunWeaponWall"
const PICKUP := ^"Upper/PickupAnchor/Remington870Pickup"
const REPORT := "res://reports/remington_870/"
const MODEL := preload("res://assets/weapons/remington_870/remington_870_model.tscn")
const MODULE_MENU := preload("res://scenes/ui/weapon_modules.tscn")
const MOE := Remington870Model.MOE_FORE_END
const CARRIER := Remington870Model.SHELL_CARRIER
const REFLEX := HK416Model.Module.REFLEX

var _failures := 0
var _capture := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var room := current_scene as NetworkWorld
	room.play_offline()
	var rack := room.get_node(RACK) as Node3D
	var pickup := rack.get_node(PICKUP) as PistolPickup
	var shotgun := pickup.weapon as Remington870Weapon
	var player := room.get_node(^"TestPlayer") as CharacterBody3D
	var camera := player.get_node(^"Camera3D") as Camera3D
	var mount := camera.get_node(^"PistolMount") as PistolAim
	player.set_physics_process(false)
	player.set_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_check(room._weapon_stands.has(pickup), "The Remington 870 registers in the upper shotgun bay")
	var cues: Array[String] = []
	for node: Node in shotgun.get_children():
		if node is AudioStreamPlayer3D and node.stream != null and node.stream.resource_path not in cues:
			cues.append(node.stream.resource_path)
	_check(cues.size() == 7, "The shot, two pump strokes, eject, load, equip and empty trigger each have a cue")
	var target := pickup.global_position + Vector3.DOWN * 0.044
	player.global_position = Vector3(target.x, 0, target.z + 1.7)
	camera.look_at(target)
	if _capture:
		root.size = Vector2i(1440, 810)
		root.scaling_3d_scale = 1.0
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT))
		room.get_node(^"HUD").hide()
		await _photo("rack")
	await physics_frame
	await physics_frame
	player._request_interaction()
	_check(pickup.taken and player._pistol == shotgun and shotgun.ammo == shotgun.tuning.capacity,
		"E equips the shotgun from the wall in the normal interaction path")
	if not pickup.taken:
		quit(1)
		return
	_check(int(shotgun.get_action_sample().x) == Action.DRAW and shotgun.model.view_pose.origin.y < -0.2,
		"Equip begins from a lowered view pose")
	player.global_position = Vector3(2.2, 0, 6.0)
	player.rotation = Vector3.ZERO
	player._look_pitch = 0.0
	camera.rotation = Vector3.ZERO
	await create_timer(0.44).timeout
	player.set_process(true)
	for frame: int in 20:
		await process_frame
	var idle := &"ArmedIdle" if player._robber != null else &"remington_870/Idle"
	var walk := &"ArmedWalk" if player._robber != null else &"remington_870/Walk"
	await _check_body_pose(player, shotgun, &"Idle_loop", idle)
	await _check_body_pose(player, shotgun, &"Walk_loop", walk)
	player.locomotion_animation = &"Idle_loop"
	player.set_process(false)
	var hands := player._pistol_hands as PistolHands
	await _pose(hands, mount, shotgun, false, 3)
	_check(shotgun.model.view_pose.is_equal_approx(Transform3D.IDENTITY), "The equip pose settles")
	await _photo("hip")
	await _pose(hands, mount, shotgun, true, 65)
	var rear := camera.to_local(shotgun.iron_sight.global_position)
	var front := camera.to_local((shotgun.model.get_node(^"FrontSightPost") as Marker3D).global_position)
	var stock := camera.to_local(shotgun.motion.to_global(shotgun.motion.stock_rear_point))
	_check(Vector2(rear.x, rear.y).length() < 0.002 and Vector2(front.x, front.y).length() < 0.002
		and front.z < rear.z and stock.z < -camera.near - 0.028, "ADS centers both sights with stock clearance")
	await _check_wrists(hands, mount, shotgun, true, "ADS")
	await _photo("ads")
	await _pose(hands, mount, shotgun, false, 45)
	await _check_wrists(hands, mount, shotgun, false, "hip")
	for frame in 6:
		mount.record_camera_turn(Vector2(0.10, -0.022))
		await _pose(hands, mount, shotgun, false, 1)
	var sway := shotgun.motion.position.length()
	await _pose(hands, mount, shotgun, false, 42)
	_check(sway > 0.004 and shotgun.motion.position.length() < sway * 0.15,
		"A sharp turn displaces the heavy weapon and the spring settles (%.4f to %.4f m)"
		% [sway, shotgun.motion.position.length()])

	var gunshots: Array[Vector3] = []
	shotgun.shot_fired.connect(func(origin: Vector3) -> void: gunshots.append(origin))
	var full := shotgun.tuning.capacity
	var grip_rest := shotgun.left_hand_grip.position
	shotgun.pull_trigger()
	await _pose(hands, mount, shotgun, false, 4)
	_check(gunshots.size() == 1 and shotgun.ammo == full - 1 and shotgun._active_casings.is_empty()
		and shotgun.motion.get_recoil_translation().z > 0.0, "A shot recoils immediately and holds its casing for the pump")
	for frame in 40:
		await _pose(hands, mount, shotgun, false, 1)
		if shotgun.get_action_sample().y >= Remington870Model.SHELL_EJECT:
			break
	_check(shotgun.left_hand_grip.position.z - grip_rest.z > 0.072 and shotgun._active_casings.size() == 1,
		"One shell ejects while the fore-end and left grip are back")
	await _check_wrists(hands, mount, shotgun, false, "pump")
	await _photo("pump")
	await _pose(hands, mount, shotgun, false, 40)
	_check(gunshots.size() == 1 and shotgun.left_hand_grip.position.is_equal_approx(grip_rest),
		"The pump closes and holding the trigger does not repeat a shot")

	shotgun.restore_travel_state(PistolWeapon.TravelState.new(shotgun.kind, full - 3, false))
	shotgun.reload()
	await _pose(hands, mount, shotgun, false, 22)
	_check(shotgun.ammo == full - 3 and shotgun.model.loading_shell.visible
		and shotgun.get_reload_hand_weight() > 0.9, "A shell is visible in the hand before its insertion commits")
	await _check_wrists(hands, mount, shotgun, false, "loading")
	await _photo("loading")
	var hand_before := shotgun.model.get_support_pose()
	shotgun.reload()
	_check(shotgun.model.get_support_pose().is_equal_approx(hand_before), "Cancellation starts from the current hand pose")
	await _pose(hands, mount, shotgun, false, 22)
	_check(shotgun.ammo == full - 3 and is_zero_approx(shotgun.get_reload_hand_weight()),
		"Cancelling an unseated shell leaves the ammo count unchanged")
	shotgun.reload()
	await _pose(hands, mount, shotgun, false, 39)
	_check(shotgun.ammo == full - 2, "The first insertion adds exactly one shell")
	shotgun.pull_trigger()
	await _pose(hands, mount, shotgun, false, 14)
	_check(gunshots.size() == 2 and shotgun.ammo == full - 3, "Fire interrupts the reload and consumes one committed shell")
	await _pose(hands, mount, shotgun, false, 45)
	shotgun.reload()
	await _pose(hands, mount, shotgun, false, 156)
	_check(shotgun.ammo == full and is_zero_approx(shotgun.get_reload_hand_weight()), "Loading stops automatically at capacity")
	await _check_fore_end_module(player, hands, mount, shotgun)
	await _check_receiver_modules(player, hands, mount, shotgun)

	shotgun.restore_travel_state(PistolWeapon.TravelState.new(shotgun.kind, 0, false))
	shotgun.pull_trigger()
	await _pose(hands, mount, shotgun, false, 3)
	_check(gunshots.size() == 3 and shotgun.get_action_sample().x == Action.READY,
		"An empty trigger pull does not fire or pump")
	var pistol := room.get_node(^"Props/WeaponWall/PistolPickup") as PistolPickup
	_check(pistol.interact(player) and player._pistol == shotgun, "Picking up a sidearm starts the shotgun's stow pose")
	await create_timer(0.31).timeout
	_check(player._pistol == pistol.weapon, "The sidearm draws after the pickup transition")
	player.server_select_quick_slot(1)
	await create_timer(0.38).timeout
	player.server_select_quick_slot(2)
	await _pose(hands, mount, shotgun, false, 8)
	_check(player._pistol == shotgun and shotgun.get_action_sample().x == Action.STOW
		and shotgun.model.view_pose.origin.y < -0.06, "Selecting the sidearm lowers the shotgun before switching")
	await _photo("stow")
	await create_timer(0.3).timeout
	_check(player._pistol == pistol.weapon, "The switch finishes on the requested slot")
	player.server_select_quick_slot(1)
	var travel := shotgun.capture_travel_state()
	_check(player._pistol == shotgun and shotgun.ammo == 0 and travel.kind == shotgun.kind
		and travel.module_mask == Remington870Model.MODULES and shotgun.get_module_mask() == Remington870Model.MODULES,
		"Slot 1 and travel preserve the shotgun, ammunition and all three modules")
	_check(room.restart_round(), "Round restart accepts the new pickup")
	await process_frame
	await process_frame
	var restored := room.get_node(RACK).get_node(PICKUP) as PistolPickup
	_check(not restored.taken and restored.weapon.is_visible_in_tree() and restored.weapon.get_module_mask() == 0,
		"The shotgun returns to the rack with the standard fore-end on restart")
	room.queue_free()
	await process_frame
	if _capture:
		await _studio()
	print("Remington 870 smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _pose(hands: PistolHands, mount: PistolAim, shotgun: Remington870Weapon, ads: bool, count: int) -> void:
	for frame in count:
		mount.update_pose(1.0 / 60.0, ads, false, shotgun.get_reload_hand_weight())
		hands.follow(shotgun)
		await process_frame


func _check_fore_end_module(player: CharacterBody3D, hands: PistolHands, mount: PistolAim, shotgun: Remington870Weapon) -> void:
	var standard_time := shotgun.get_pump_duration()
	var menu := MODULE_MENU.instantiate() as WeaponModulesMenu
	player.add_child(menu)
	menu.module_selected.connect(player._request_weapon_module)
	menu.open(shotgun, player.camera, null)
	_check(menu._buttons.size() == 3 and menu._slots_by_flag.has(MOE), "The shotgun menu presents its own fore-end slot")
	menu._buttons[0].pressed.emit()
	var standard_option := menu._options.get_child(0) as Button
	var moe_option := menu._options.get_child(1) as Button
	moe_option.pressed.emit()
	var model := shotgun.model
	_check(shotgun.get_module_mask() == MOE and player._body_shotgun_model.module_mask == MOE
		and model._moe_fore_end.visible and not model._standard_fore_end.visible and "−10%" in menu._description.text,
		"Selecting MOE switches the view and body geometry and describes the buff")
	_check(is_equal_approx(shotgun.get_pump_duration(), standard_time * 0.90), "MOE shortens the pump by exactly ten percent")
	shotgun.pull_trigger()
	await _pose(hands, mount, shotgun, false, 2)
	_check(shotgun.get_action_sample().x == Action.PUMP
		and is_equal_approx(shotgun._action_duration(), standard_time * 0.90), "A shot starts an accelerated pump cycle")
	for frame in 36:
		await _pose(hands, mount, shotgun, false, 1)
		if shotgun.get_action_sample().y >= Remington870Model.SHELL_EJECT:
			break
	_check(model._moe_fore_end.get_parent() == model.pump and model.pump.position.z > 0.072,
		"The replacement follows the slide through its full rear stroke")
	await _check_wrists(hands, mount, shotgun, false, "MOE pump")
	standard_option.pressed.emit()
	_check(shotgun.get_module_mask() == 0 and model._standard_fore_end.visible and not model._moe_fore_end.visible
		and is_equal_approx(shotgun._action_duration(), standard_time * 0.90),
		"The standard option restores the model and the ongoing stroke keeps its starting timing")
	await _pose(hands, mount, shotgun, false, 40)
	_check(shotgun.get_action_sample().x == Action.READY and is_equal_approx(shotgun.get_pump_duration(), standard_time),
		"The next stroke uses the standard timing")
	moe_option.pressed.emit()
	menu.close()
	menu.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _select_module(menu: WeaponModulesMenu, flag: int, enabled: bool) -> void:
	var index := menu._slots_by_flag[flag]
	if menu._selected_slot != index:
		menu._buttons[index].pressed.emit()
	for option: Button in menu._options.get_children():
		if option.get_meta("flag") == (flag if enabled else 0):
			option.pressed.emit()
			return


func _check_receiver_modules(player: CharacterBody3D, hands: PistolHands, mount: PistolAim,
		shotgun: Remington870Weapon) -> void:
	var menu := MODULE_MENU.instantiate() as WeaponModulesMenu
	player.add_child(menu)
	menu.module_selected.connect(player._request_weapon_module)
	menu.open(shotgun, player.camera, null)
	_select_module(menu, MOE, false)
	_select_module(menu, CARRIER, true)
	var full := shotgun.get_magazine_capacity()
	var standard_time := shotgun.tuning.shell_duration
	_check(shotgun.model.shell_carrier.visible and player._body_shotgun_model.shell_carrier.visible
		and "−15%" in menu._description.text, "The carrier slot equips the shell rack in both views")
	_check(is_equal_approx(shotgun.get_shell_duration(), standard_time * 0.85)
		and is_equal_approx(shotgun.get_pump_duration(), shotgun.tuning.pump_duration),
		"The carrier shortens shell insertion by 15 percent with stock pump timing")
	shotgun.restore_travel_state(PistolWeapon.TravelState.new(shotgun.kind, full - 2, false))
	shotgun.reload()
	await _pose(hands, mount, shotgun, false, 2)
	_check(shotgun.get_action_sample().x == Action.LOAD
		and is_equal_approx(shotgun._action_duration(), standard_time * 0.85), "Reload starts an accelerated shell insertion")
	_select_module(menu, CARRIER, false)
	_check(is_equal_approx(shotgun._action_duration(), standard_time * 0.85), "The active insertion keeps its starting duration")
	await _pose(hands, mount, shotgun, false, 40)
	_check(shotgun.get_action_sample().x == Action.LOAD and shotgun.ammo == full - 1
		and is_equal_approx(shotgun._action_duration(), standard_time), "The next insertion uses standard timing after removing the carrier")
	await _pose(hands, mount, shotgun, false, 54)
	_check(shotgun.ammo == full, "The carrier keeps the existing ammunition capacity")
	_select_module(menu, MOE, true)
	_select_module(menu, CARRIER, true)
	_select_module(menu, REFLEX, true)
	_check(shotgun.get_module_mask() == Remington870Model.MODULES and shotgun.model.optic_mount.visible
		and player._body_shotgun_model.optic_mount.visible, "The red dot combines with both other modules in the view and body models")
	await _photo("modules")
	menu.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _pose(hands, mount, shotgun, true, 65)
	var camera := player.camera as Camera3D
	var sight := camera.to_local(shotgun.get_ads_sight().global_position)
	shotgun.update_view_sight(camera, false)
	var dot := shotgun.get_reflex_sight()
	_check(shotgun.get_ads_sight() == shotgun.model.reflex_aim and Vector2(sight.x, sight.y).length() < 0.002
		and dot != null and (dot._lens.get_instance_shader_parameter(&"shot_direction_world") as Vector3).is_equal_approx(-camera.global_basis.z),
		"ADS centers the active lens and projects the red dot along the aim direction")
	await _photo("reflex_ads")
	menu.open(shotgun, camera, null)
	_select_module(menu, REFLEX, false)
	await _pose(hands, mount, shotgun, true, 65)
	sight = camera.to_local(shotgun.iron_sight.global_position)
	_check(shotgun.get_reflex_sight() == null and Vector2(sight.x, sight.y).length() < 0.002,
		"Removing the optic restores alignment with the iron sights")
	_select_module(menu, REFLEX, true)
	menu.close()
	menu.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	await _pose(hands, mount, shotgun, false, 36)


func _check_body_pose(player: CharacterBody3D, shotgun: Remington870Weapon,
		locomotion: StringName, clip: StringName) -> void:
	player.locomotion_animation = locomotion
	var skeleton := player._skeleton as Skeleton3D
	var body := player._body_shotgun_model as Remington870Model
	var distances: Array[float] = []
	for frame in 5:
		await process_frame
	skeleton.skeleton_updated.connect(func() -> void:
		var right := skeleton.get_bone_global_pose(skeleton.find_bone(&"RightHand"))
		var left := skeleton.get_bone_global_pose(skeleton.find_bone(&"LeftHand"))
		var shoulder := skeleton.get_bone_global_pose(skeleton.find_bone(&"RightUpperArm"))
		var gun := right * body.transform
		distances.append(left.origin.distance_to(gun * body.support_grip.position))
		distances.append(shoulder.origin.distance_to(gun * shotgun.motion.stock_rear_point))
	, CONNECT_ONE_SHOT)
	await process_frame
	await process_frame
	_check(player._character_animation_player.current_animation == clip and distances.size() == 2
		and distances[0] < 0.015 and distances[1] < 0.12,
		"The %s pose keeps the support hand on the fore-end and the stock at the shoulder (%s m)" % [clip, distances])


func _check_wrists(hands: PistolHands, mount: PistolAim, shotgun: Remington870Weapon, ads: bool, label: String) -> void:
	var errors: Array[float] = []
	var skeleton := hands._skeleton
	skeleton.skeleton_updated.connect(func() -> void:
		var left := shotgun.left_hand_grip.global_transform.interpolate_with(shotgun.get_reload_hand_target(), shotgun.get_reload_hand_weight())
		errors.append(_wrist_error(skeleton, &"RightHand", shotgun.right_hand_grip.global_position))
		errors.append(_wrist_error(skeleton, &"LeftHand", left.origin))
	, CONNECT_ONE_SHOT)
	await _pose(hands, mount, shotgun, ads, 2)
	_check(errors.size() == 2 and errors.max() < 0.02, "Both wrists reach their %s targets (%s m)" % [label, errors])


func _wrist_error(skeleton: Skeleton3D, bone: StringName, target: Vector3) -> float:
	var wrist := skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	return skeleton.to_global(wrist.origin).distance_to(target)


func _photo(name: String) -> void:
	if not _capture:
		return
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(REPORT + name + ".png") == OK, "Captured " + name)


func _studio() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	stage.add_child(MODEL.instantiate())
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.64
	var environment := preload("res://lighting/studio_environment.tres").duplicate() as Environment
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#7c8590")
	camera.environment = environment
	stage.add_child(camera)
	camera.make_current()
	for offset: Vector3 in [Vector3(1, 2, -1), Vector3(-0.6, 1.1, 0.8), Vector3(0.7, 0.1, 1.4)]:
		var lamp := DirectionalLight3D.new()
		lamp.light_energy = 0.70
		stage.add_child(lamp)
		lamp.look_at_from_position(offset, Vector3.ZERO)
	var center := Vector3(0, -0.064, -0.207)
	camera.look_at_from_position(center + Vector3(1.65, 0, 0), center)
	await process_frame
	await _photo("side")
	camera.look_at_from_position(center + Vector3(1.3, 0.35, -0.70), center)
	await process_frame
	await _photo("detail")
	stage.queue_free()
	await process_frame
	await RenderingServer.frame_post_draw


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		_failures += 1
		push_error(label)
