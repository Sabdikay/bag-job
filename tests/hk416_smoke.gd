extends SceneTree
## Use --fixed-fps 60. Add -- --capture in Forward+ to save the review views.

const REPORT := "res://reports/hk416/"
## Joint origins sampled from the two saved Blender poses, in Godot weapon space.
const VERTICAL_GRIP_JOINTS := {
	&"LeftThumbDistal": Vector3(0.013087, 0.046786, -0.278745),
	&"LeftIndexDistal": Vector3(-0.000575, 0.043741, -0.323682),
	&"RightRingDistal": Vector3(-0.018239, -0.009837, -0.024389),
	&"LeftLowerArm": Vector3(-0.184937, 0.013536, -0.056306),
	&"RightLowerArm": Vector3(0.153401, -0.077984, 0.214841),
}
const HAND_STOP_JOINTS := {
	&"LeftLowerArm": Vector3(-0.159167, 0.053087, -0.056745),
	&"LeftHand": Vector3(-0.053415, 0.041995, -0.250155),
	&"LeftThumbDistal": Vector3(-0.030999, 0.073952, -0.321312),
	&"LeftIndexProximal": Vector3(0.015364, 0.042324, -0.314846),
	&"LeftIndexDistal": Vector3(0.038667, 0.070094, -0.327303),
	&"LeftMiddleDistal": Vector3(0.029893, 0.068617, -0.303783),
	&"LeftRingDistal": Vector3(0.033111, 0.070073, -0.285827),
	&"LeftLittleDistal": Vector3(0.034784, 0.071058, -0.268129),
}
var failures := 0
var capture := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error(label)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _photo(label: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(REPORT + label + ".png") == OK, label + " capture")


func _studio() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var model := preload("res://assets/weapons/hk416/hk416.tscn").instantiate() as HK416Model
	stage.add_child(model)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#899197")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.6
	env.ssao_enabled = true
	env.ssao_radius = 0.075
	env.ssao_intensity = 1.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("#a2b4cd")
	sky.sky_horizon_color = Color("#fff7e7")
	sky.ground_bottom_color = Color("#42474d")
	env.sky.sky_material = sky
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.55
	camera.near = 0.01
	camera.make_current()
	for p: Vector3 in [Vector3(-2, 3, -1), Vector3(2, 1, 2)]:
		var light := DirectionalLight3D.new()
		stage.add_child(light)
		light.light_energy = 1.25
		light.look_at_from_position(p, Vector3.ZERO)
	var center := Vector3(0, 0.032, -0.143)
	camera.look_at_from_position(center + Vector3.LEFT, center)
	await _frames(6)
	await _photo("side")
	camera.look_at_from_position(center + Vector3(-1, 0.32, -0.44), center)
	await _frames(4)
	await _photo("three-quarter")
	model.set_modules(HK416Model.Module.REFLEX)
	var optic_center := Vector3(0, 0.177, -0.122)
	camera.size = 0.12
	camera.look_at_from_position(optic_center + Vector3(-0.26, 0.15, -0.24), optic_center)
	await _frames(6)
	await _photo("reflex-detail")
	model.set_modules(HK416Model.Module.ACOG)
	camera.size = 0.13
	camera.look_at_from_position(optic_center + Vector3(-0.26, 0.15, -0.19), optic_center)
	await _frames(6)
	await _photo("acog-detail")
	model.set_modules(HK416Model.Module.SCOPE_2X)
	await _frames(6)
	await _photo("scope-2x-detail")
	model.set_modules(HK416Model.Module.MUZZLE_BRAKE)
	var muzzle_center := Vector3(0, 0.105, -0.580)
	camera.size = 0.115
	camera.look_at_from_position(muzzle_center + Vector3(-0.33, 0.12, -0.22), muzzle_center)
	await _frames(6)
	await _photo("muzzle-brake-detail")
	model.set_modules(HK416Model.Module.COMPENSATOR)
	await _frames(6)
	await _photo("compensator-detail")
	model.set_modules(HK416Model.Module.FLASH_HIDER)
	await _frames(6)
	await _photo("flash-hider-detail")
	model.set_modules(HK416Model.Module.ANGLED_GRIP)
	var grip_center := Vector3(0, 0.051, -0.273)
	camera.size = 0.12
	camera.look_at_from_position(grip_center + Vector3(-0.30, -0.10, -0.19), grip_center)
	await _frames(6)
	await _photo("angled-grip-detail")
	model.set_modules(HK416Model.Module.HAND_STOP)
	camera.look_at_from_position(grip_center + Vector3(-0.30, -0.028, -0.085), grip_center)
	await _frames(6)
	await _photo("hand-stop-detail")
	stage.queue_free()
	await process_frame


func _run() -> void:
	capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	if capture:
		root.size = Vector2i(1440, 810)
		root.scaling_3d_scale = 1.0
		root.msaa_3d = Viewport.MSAA_4X
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT))
		await _studio()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var room := current_scene as NetworkWorld
	room.play_offline()
	var actor := room.get_node("TestPlayer") as CharacterBody3D
	var camera := actor.get_node("Camera3D") as Camera3D
	var mount := camera.get_node("PistolMount") as PistolAim
	var pickup := room.get_node("Props/WeaponWall/HK416Pickup") as PistolPickup
	var rifle := pickup.weapon as HK416Weapon
	actor.set_physics_process(false)
	actor.set_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	actor.position = Vector3(pickup.global_position.x, 0, pickup.global_position.z + 1.25)
	camera.look_at(pickup.global_position + Vector3.UP * 0.06)
	await physics_frame
	var ray := camera.get_node("InteractionRay") as RayCast3D
	ray.force_raycast_update()
	_check(ray.get_collider() == pickup, "Interaction ray resolves the HK416 pickup")
	actor._request_interaction()
	_check(pickup.taken and rifle.get_parent() == mount and rifle.profile.weapon_id == &"hk416", "Equip through the showroom interaction")
	if not pickup.taken:
		quit(1)
		return
	actor.position = Vector3(0, 0, 6)
	camera.rotation = Vector3.ZERO
	actor.set_process(true)
	room.get_node("HUD").hide()
	await _frames(20)
	var hands := camera.get_node("PistolHands") as PistolHands
	var model := rifle.get_node("Recoil/HK416/Model")
	_check(rifle.model.module_mask == HK416Model.STANDARD and model.get_node("HolographicSight").visible and model.get_node("VerticalForegrip").visible and not model.get_node("FrontSight").visible and not model.get_node("RearSight").visible, "Both modules installed; mechanical sights removed")
	_check(rifle.motion.recoil_scale.is_equal_approx(Vector2(1.0, 0.7)), "Default vertical grip has its recoil bonus on pickup")
	for part in ["Receiver", "Handguard", "Barrel", "MuzzleDevice", "TopRail", "FrontSight", "RearSight", "Stock", "Grip", "Trigger", "MagazinePivot/Magazine", "ChargingHandle"]:
		_check(model.get_node_or_null(part) is MeshInstance3D, part + " is a distinct mesh")
	_check(actor._body_rifle_model.is_visible_in_tree(), "Full body carries the selected model")
	await _check_side_laser(room, actor, rifle)
	_check_side_flashlight(actor, rifle)
	await _saved_grip(actor._skeleton, actor._body_rifle_model, "body")
	await _saved_grip(hands.get_node("Skeleton3D"), rifle.model, "FPS")
	await _wrists(hands, rifle, false, "hip")
	await _photo("hip")
	actor._request_weapon_module(HK416Model.Module.ANGLED_GRIP, true)
	await _frames(5)
	await _wrists(hands, rifle, false, "angled grip")
	await _check_wrapped_fingers(hands.get_node("Skeleton3D"), rifle.model, "FPS angled grip hip")
	await _check_wrapped_fingers(actor._skeleton, actor._body_rifle_model, "body angled grip")
	await _photo("angled-grip-hip")
	actor._request_weapon_module(HK416Model.Module.HAND_STOP, true)
	await _frames(5)
	_check(rifle.model.module_mask == (HK416Model.Module.HOLOGRAPHIC | HK416Model.Module.HAND_STOP)
			and rifle.model.get_node("HandStop").visible and actor._body_rifle_model.get_node("HandStop").visible
			and not rifle.model.get_node("AngledForegrip").visible
			and rifle.left_hand_grip.transform.is_equal_approx(rifle.model.get_node("HandStopPose").transform),
			"Hand stop replaces the angled grip in both views, retains the optic and sets the wrist target")
	_check(rifle.motion.recoil_scale.is_equal_approx(Vector2.ONE), "Hand stop uses base recoil")
	await _wrists(hands, rifle, false, "hand stop hip")
	await _saved_grip(hands.get_node("Skeleton3D"), rifle.model, "FPS hand stop", HAND_STOP_JOINTS)
	await _saved_grip(actor._skeleton, actor._body_rifle_model, "body hand stop", HAND_STOP_JOINTS)
	await _photo("hand-stop-hip")
	actor._request_weapon_module(HK416Model.Module.FOREGRIP, true)
	actor.set_process(false)
	for i in 55:
		mount.update_pose(1.0 / 60.0, true)
		hands.follow(rifle)
		await process_frame
	var sight := camera.to_local(rifle.iron_sight.global_position)
	var lens := camera.to_local(rifle.model.get_node("Lens").global_position)
	_check(Vector2(sight.x, sight.y).length() < .001 and sight.distance_to(lens) < .001, "Holographic window centers in ADS")
	await _photo("ads-holographic")
	var reflex_mesh := rifle.model.get_node("ReflexSight") as Node3D
	var reflex_lens := reflex_mesh.get_node("Lens") as MeshInstance3D
	actor._request_weapon_module(HK416Model.Module.REFLEX, true)
	for i in 30:
		mount.update_pose(1.0 / 60.0, true)
		hands.follow(rifle)
		await process_frame
	sight = camera.to_local(rifle.iron_sight.global_position)
	_check(rifle.model.module_mask == (HK416Model.Module.REFLEX | HK416Model.Module.FOREGRIP)
			and reflex_mesh.visible and actor._body_rifle_model.get_node("ReflexSight").visible
			and not rifle.model.get_node("Lens").visible and not model.get_node("HolographicSight").visible
			and not model.get_node("FrontSight").visible and not model.get_node("RearSight").visible,
			"Reflex sight replaces the holographic sight in both views and preserves the foregrip")
	_check(Vector2(sight.x, sight.y).length() < .001 and sight.distance_to(camera.to_local(reflex_lens.global_position)) < .001,
			"Reflex window centers in ADS")
	await _photo("ads-reflex")
	var acog := rifle.model.get_node("ACOG") as Node3D
	var ocular := acog.get_node("Ocular") as MagnifiedSight
	actor._request_weapon_module(HK416Model.Module.ACOG, true)
	for i in 36:
		mount.update_pose(1.0 / 60.0, true)
		hands.follow(rifle)
		await process_frame
	sight = camera.to_local(rifle.iron_sight.global_position)
	_check(rifle.model.module_mask == (HK416Model.Module.ACOG | HK416Model.Module.FOREGRIP)
			and acog.visible and actor._body_rifle_model.get_node("ACOG").visible and not reflex_mesh.visible
			and not model.get_node("FrontSight").visible and not model.get_node("RearSight").visible,
			"ACOG replaces the reflex sight in both views and preserves the foregrip")
	_check(Vector2(sight.x, sight.y).length() < .001 and sight.distance_to(camera.to_local(ocular.global_position)) < .001,
			"ACOG ocular centers in ADS")
	_check_scope_feed(ocular, mount, camera, 4.0, "ACOG")
	await _wrists(hands, rifle, false, "ACOG ADS")
	await _photo_scope(room, camera, "ads-acog")
	var scope_2x := rifle.model.get_node("Scope2X") as Node3D
	var ocular_2x := scope_2x.get_node("Ocular") as MagnifiedSight
	actor._request_weapon_module(HK416Model.Module.SCOPE_2X, true)
	for i in 36:
		mount.update_pose(1.0 / 60.0, true)
		hands.follow(rifle)
		await process_frame
	sight = camera.to_local(rifle.iron_sight.global_position)
	_check(rifle.model.module_mask == (HK416Model.Module.SCOPE_2X | HK416Model.Module.FOREGRIP)
			and scope_2x.visible and actor._body_rifle_model.get_node("Scope2X").visible and not acog.visible
			and ocular._feed != null and ocular._feed.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"2x scope replaces the ACOG and stops its feed in both views")
	_check(Vector2(sight.x, sight.y).length() < .001 and sight.distance_to(camera.to_local(ocular_2x.global_position)) < .001,
			"2x scope ocular centers in ADS")
	_check_scope_feed(ocular_2x, mount, camera, 2.0, "2x scope")
	await _photo_scope(room, camera, "ads-scope-2x")
	actor._request_weapon_module(HK416Model.Module.HOLOGRAPHIC, true)
	_check(rifle.model.module_mask == HK416Model.STANDARD and not scope_2x.visible, "Holographic sight replaces the 2x scope")
	_check(ocular_2x._feed != null and ocular_2x._feed.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"Switching optics stops the scope feed")
	var grip_position := rifle.left_hand_grip.position
	var grip_basis := rifle.left_hand_grip.basis
	if capture:
		var hud := room.get_node("HUD") as CanvasLayer
		hud.show()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_key(KEY_T)
		await _frames(2)
		var menu := actor._module_menu as WeaponModulesMenu
		_check(menu != null and menu.visible and not hud.visible, "T opens attachment selection and hides the HUD")
		if menu == null or not menu.visible:
			quit(1)
			return
		var overlay := menu.get_node("Overlay")
		var picker := overlay.get_node("Picker") as PanelContainer
		var options := picker.get_node("Content/Options")
		var ammo_before := rifle.ammo
		for i in 30:
			mount.update_pose(1.0 / 60.0, false)
			hands.follow(rifle, mount.get_pullback(), mount.get_inspection_weight())
		var barrel := camera.global_basis.inverse() * -rifle.motion.global_basis.z
		_check(barrel.x < -0.7 and barrel.y > 0.4, "Inspection raises and turns the rifle across the view")
		await _wrists(hands, rifle, false, "inspection", camera)
		await _photo("modules-menu")
		_click(overlay.get_node("Muzzle") as Button)
		await _frames(2)
		var suppressor_option := options.get_child(1) as Button
		var brake_option := options.get_child(2) as Button
		var compensator_option := options.get_child(3) as Button
		var flash_hider_option := options.get_child(4) as Button
		var description := picker.get_node("Content/Description") as Label
		_check(not suppressor_option.disabled and not brake_option.disabled and not compensator_option.disabled
				and not flash_hider_option.disabled, "Muzzle slot offers all four attachments")
		_click(suppressor_option)
		_check(suppressor_option.button_pressed and rifle.model.get_node("Suppressor").visible
				and rifle.ammo == ammo_before, "Click installs the suppressor without shooting")
		_check(description.visible and "убирает вспышку" in description.text and "60%" in description.text,
				"Suppressor menu describes the flash and hearing reduction")
		await _frames(4)
		await _photo("modules-suppressor")
		_click(brake_option)
		_check(brake_option.button_pressed and not suppressor_option.button_pressed and description.visible
				and "20% ко всей отдаче" in description.text and rifle.ammo == ammo_before,
				"Click replaces the suppressor and shows the muzzle brake description")
		await _frames(4)
		await _photo("modules-muzzle-brake")
		_click(compensator_option)
		_check(compensator_option.button_pressed and not brake_option.button_pressed and description.visible
				and "30% вертикальной отдачи" in description.text and rifle.ammo == ammo_before,
				"Click equips the compensator and shows its vertical recoil description")
		await _frames(4)
		await _photo("modules-compensator")
		_click(flash_hider_option)
		_check(flash_hider_option.button_pressed and not compensator_option.button_pressed and description.visible
				and "10% ко всей отдаче" in description.text and rifle.ammo == ammo_before,
				"Click equips the flash hider and shows its effects")
		await _frames(4)
		await _photo("modules-flash-hider")
		_click(options.get_child(0) as Button)
		_check(rifle.model.module_mask == HK416Model.STANDARD and rifle.shot_audio.bus == &"SFX" and not description.visible,
				"Stock option restores the original muzzle and sound")
		var side_slot := overlay.get_node("Side") as Button
		_click(side_slot)
		await _frames(2)
		var flashlight_option := options.get_child(1) as Button
		var laser_option := options.get_child(2) as Button
		_check(side_slot.size.x == side_slot.size.y and picker.visible and not flashlight_option.disabled
			and not laser_option.disabled, "The HK416 side slot offers the flashlight and laser")
		_click(flashlight_option)
		_check(flashlight_option.button_pressed and rifle.model.get_node(^"SideFlashlight/Light").is_visible_in_tree()
			and rifle.ammo == ammo_before, "The flashlight activates from the module menu")
		await _photo("modules-side-flashlight")
		_click(laser_option)
		_check(laser_option.button_pressed and rifle.model.get_node(^"SideLaser").is_visible_in_tree()
			and not rifle.model.get_node(^"SideFlashlight/Light").is_visible_in_tree(),
				"The laser replaces the flashlight in the same slot")
		await _photo("modules-side-laser")
		_click(options.get_child(0) as Button)
		_click(overlay.get_node("Magazine") as Button)
		await _frames(2)
		var extended_option := options.get_child(1) as Button
		_check(not extended_option.disabled, "The HK416 menu offers the extended magazine")
		_click(extended_option)
		_check(extended_option.button_pressed and rifle.get_magazine_capacity() == 40 and rifle.ammo == ammo_before,
				"The extended option selects 40 rounds without adding ammo")
		await _photo("modules-extended-magazine")
		_click(options.get_child(0) as Button)
		_click(overlay.get_node("Optic") as Button)
		await _frames(2)
		var holographic := options.get_child(1) as Button
		var reflex := options.get_child(2) as Button
		var scope_option := options.get_child(3) as Button
		var scope_2x_option := options.get_child(4) as Button
		_check(holographic.button_pressed and not reflex.disabled and not scope_option.disabled and not scope_2x_option.disabled,
				"Optic offers both magnified sights")
		await _photo("modules-optic")
		_click(reflex)
		_check(reflex.button_pressed and not holographic.button_pressed and reflex_mesh.visible and rifle.ammo == ammo_before,
				"Click equips the reflex sight without shooting")
		await _frames(2)
		await _photo("modules-optic-reflex")
		_click(scope_option)
		_check(scope_option.button_pressed and not reflex.button_pressed and acog.visible and rifle.ammo == ammo_before
				and description.visible and "4×" in description.text, "Click equips the ACOG and shows 4× magnification")
		await _frames(2)
		await _photo("modules-acog")
		_click(scope_2x_option)
		_check(scope_2x_option.text == "2x прицел" and scope_2x_option.button_pressed and not scope_option.button_pressed
				and scope_2x.visible and rifle.ammo == ammo_before and description.visible and "2×" in description.text,
				"Click selects 2x прицел and shows the lens magnification")
		await _frames(2)
		await _photo("modules-scope-2x")
		_click(options.get_child(0) as Button)
		_check(rifle.model.module_mask == HK416Model.Module.FOREGRIP and rifle.ammo == ammo_before, "Click selects mechanical sights without shooting")
		_click(holographic)
		_check(rifle.model.module_mask == HK416Model.STANDARD, "Holographic sight can be selected again")
		_key(KEY_1)
		_check(rifle.model.module_mask == (HK416Model.Module.REFLEX | HK416Model.Module.FOREGRIP), "The optic shortcut advances to the reflex sight")
		_key(KEY_1)
		_check(rifle.model.module_mask == (HK416Model.Module.ACOG | HK416Model.Module.FOREGRIP), "The optic shortcut advances to the ACOG")
		_key(KEY_1)
		_check(rifle.model.module_mask == (HK416Model.Module.SCOPE_2X | HK416Model.Module.FOREGRIP), "The optic shortcut advances to the 2x scope")
		_key(KEY_1)
		_check(rifle.model.module_mask == HK416Model.Module.FOREGRIP, "The optic shortcut cycles back to the mechanical sights")
		_click(overlay.get_node("Grip") as Button)
		await _frames(2)
		var vertical_option := options.get_child(1) as Button
		var angled_option := options.get_child(2) as Button
		_check(vertical_option.button_pressed and not angled_option.disabled and "30%" in description.text,
				"Grip menu describes the vertical grip and offers the angled grip")
		await _photo("modules-grip")
		_click(angled_option)
		_check(angled_option.button_pressed and not vertical_option.button_pressed and "20%" in description.text
				and rifle.ammo == ammo_before, "Click equips the angled grip and describes its horizontal recoil bonus")
		await _frames(4)
		await _photo("modules-angled-grip")
		var stop_option := options.get_child(3) as Button
		_check(not stop_option.disabled and stop_option.text == "Упор", "Grip menu offers the hand stop")
		_click(stop_option)
		_check(stop_option.button_pressed and not angled_option.button_pressed and description.visible
				and rifle.model.module_mask == HK416Model.Module.HAND_STOP and rifle.ammo == ammo_before
				and "20%" in description.text and "15%" in description.text,
				"Click equips the hand stop and shows both handling bonuses without shooting")
		await _frames(4)
		await _photo("modules-hand-stop")
		_click(options.get_child(0) as Button)
		_check(rifle.model.module_mask == 0, "Click selects the bare handguard")
		for i in 4:
			hands.follow(rifle, mount.get_pullback(), mount.get_inspection_weight())
			await process_frame
		await _wrists(hands, rifle, false, "stock inspection", camera)
		await _photo("modules-stock")
		_key(KEY_2)
		_check(rifle.model.module_mask == HK416Model.Module.FOREGRIP, "The foregrip shortcut restores the foregrip")
		_key(KEY_2)
		_check(rifle.model.module_mask == HK416Model.Module.ANGLED_GRIP, "The foregrip shortcut selects the angled grip")
		_key(KEY_2)
		_check(rifle.model.module_mask == HK416Model.Module.HAND_STOP, "The foregrip shortcut advances to the hand stop")
		_key(KEY_2)
		_check(rifle.model.module_mask == 0, "The foregrip shortcut cycles back to the bare handguard")
		_key(KEY_ESCAPE)
		_check(menu.visible and not picker.visible, "Esc closes the picker before closing inspection")
		_key(KEY_ESCAPE)
		await _frames(2)
		_check(not menu.visible and hud.visible and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Esc closes attachment selection and restores the HUD")
		_key(KEY_T)
		_key(KEY_T)
		_check(not menu.visible, "T closes attachment selection")
		_key(KEY_T)
		_click(overlay.get_node("Close") as Button)
		_check(not menu.visible and hud.visible, "Done closes attachment selection")
		hud.hide()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		actor._request_weapon_module(HK416Model.Module.HOLOGRAPHIC, false)
		actor._request_weapon_module(HK416Model.Module.FOREGRIP, false)
	_check(rifle.model.module_mask == 0 and model.get_node("FrontSight").visible and model.get_node("RearSight").visible and not rifle.model.get_node("Lens").visible and not reflex_mesh.visible and not model.get_node("VerticalForegrip").visible, "Both modules detach and mechanical sights return")
	_check(grip_position.distance_to(rifle.left_hand_grip.position) > .02 and grip_basis.get_rotation_quaternion().angle_to(rifle.left_hand_grip.quaternion) > 1.0, "Support wrist turns back onto the handguard")
	actor._request_weapon_module(HK416Model.Module.FOREGRIP, true)
	_check(rifle.model.module_mask == HK416Model.Module.FOREGRIP and rifle.left_hand_grip.position.is_equal_approx(grip_position), "Foregrip and optics are independent")
	for i in 30:
		mount.update_pose(1.0 / 60.0, true)
		hands.follow(rifle)
	sight = camera.to_local(rifle.iron_sight.global_position)
	var front := model.get_node("FrontSight") as Node3D
	# Top midpoint of the authored front post, relative to the hinge.
	var post := camera.to_local(front.to_global(Vector3(0, 0.029025, 0.00161)))
	_check(Vector2(sight.x, sight.y).length() < .001 and Vector2(post.x, post.y).length() < .001,
			"Rear aperture and front post meet the camera centerline in ADS")
	await _wrists(hands, rifle, false, "ADS")
	await _photo("ads")
	actor._request_weapon_module(HK416Model.Module.ANGLED_GRIP, true)
	hands.follow(rifle)
	await _wrists(hands, rifle, false, "angled grip ADS")
	await _check_wrapped_fingers(hands.get_node("Skeleton3D"), rifle.model, "FPS angled grip ADS")
	await _photo("angled-grip-ads")
	actor._request_weapon_module(HK416Model.Module.HAND_STOP, true)
	hands.follow(rifle)
	await _wrists(hands, rifle, false, "hand stop ADS")
	await _saved_grip(hands.get_node("Skeleton3D"), rifle.model, "FPS hand stop ADS", HAND_STOP_JOINTS)
	await _photo("hand-stop-ads")
	actor._request_weapon_module(HK416Model.Module.FOREGRIP, true)
	hands.follow(rifle)
	for i in 8:
		mount.apply_look(Vector2(0.08, 0.06), true)
		mount.update_pose(1.0 / 60.0, true)
	sight = camera.to_local(rifle.iron_sight.global_position)
	_check(Vector2(sight.x, sight.y).length() < 0.002, "Sights stay centered during a fast ADS turn")
	for i in 50:
		mount.update_pose(1.0 / 60.0, true)
	sight = camera.to_local(rifle.iron_sight.global_position)
	_check(Vector2(sight.x, sight.y).length() < 0.001, "Sights settle after the turn")
	mount.reset_aim()
	actor.set_process(true)
	await _frames(20)
	actor._request_weapon_module(HK416Model.Module.HOLOGRAPHIC, true)
	actor._request_weapon_module(HK416Model.Module.FOREGRIP, false)
	_check(rifle.model.module_mask == HK416Model.Module.HOLOGRAPHIC and not model.get_node("FrontSight").visible and not model.get_node("VerticalForegrip").visible, "Optic can be used without a foregrip")
	actor._request_weapon_module(HK416Model.Module.FOREGRIP, true)
	var starting_ammo := rifle.ammo
	var impact_before := rifle._impact_index
	rifle.pull_trigger()
	rifle.release_trigger()
	await physics_frame
	await physics_frame
	_check(rifle.ammo == starting_ammo - 1 and rifle._flash.is_visible_in_tree() and rifle.motion.position.z > 0,
			"Firing consumes a round, shows the muzzle flash and moves the recoil spring")
	_check(room.get_node_or_null("AR15ShellCasing") != null, "Firing ejects a casing")
	await _photo("fire")
	await _frames(26)
	_check(rifle._impact_index != impact_before, "The shot registers a showroom wall impact")
	var stock_muzzle := rifle._muzzle.position
	var stock_bore_start := rifle._get_bore_start(stock_muzzle, Vector3.FORWARD, Vector3.INF)
	actor._request_weapon_module(HK416Model.Module.SUPPRESSOR, true)
	var suppressor := rifle.model.get_node("Suppressor") as Node3D
	var tip := suppressor.get_node("Tip") as Marker3D
	_check(suppressor.is_visible_in_tree() and actor._body_rifle_model.get_node("Suppressor").visible
			and not model.get_node("MuzzleDevice").visible, "Suppressor replaces the stock muzzle device in both views")
	_check(rifle._muzzle.global_position.is_equal_approx(tip.global_position)
			and mount._muzzle_point.is_equal_approx(rifle.motion.to_local(tip.global_position))
			and rifle._get_bore_start(rifle._muzzle.position, Vector3.FORWARD, Vector3.INF).is_equal_approx(stock_bore_start),
			"Suppressed shot and obstruction probe use the tip while the chamber stays fixed")
	var suppressed_bus := AudioServer.get_bus_index(&"SuppressedShots")
	_check(suppressed_bus >= 0 and AudioServer.get_bus_send(suppressed_bus) == &"SFX"
			and AudioServer.get_bus_effect(suppressed_bus, 0) is AudioEffectLowPassFilter
			and AudioServer.get_bus_volume_db(suppressed_bus) < 0.0,
			"Suppressed audio passes through the quiet filtered SFX bus")
	var burst_ticks: Array[int] = []
	var burst_origins: Array[Vector3] = []
	var record_shot := func(origin: Vector3) -> void:
		burst_ticks.append(Engine.get_physics_frames())
		burst_origins.append(origin - rifle.get_ballistic_transform(tip.global_transform).origin)
	rifle.shot_fired.connect(record_shot)
	_check(rifle.toggle_automatic(), "HK416 switches to automatic")
	rifle.pull_trigger()
	await create_timer(0.14).timeout
	_check(rifle.shot_audio.bus == &"SuppressedShots" and rifle.shot_audio.playing
			and not rifle._flash.visible and is_equal_approx(rifle.get_shot_noise_scale(), 0.4),
			"Suppressed firing lowers the noise and hides the muzzle flash")
	await create_timer(0.83).timeout
	rifle.release_trigger()
	rifle.shot_fired.disconnect(record_shot)
	var expected_ticks := (burst_ticks.size() - 1) * Engine.physics_ticks_per_second * 60.0 / 850.0
	_check(burst_ticks.size() >= 12 and absf(burst_ticks.back() - burst_ticks.front() - expected_ticks) <= 1.0,
			"HK416 automatic fire averages 850 rounds per minute across physics ticks")
	_check(not burst_origins.is_empty() and burst_origins.all(func(offset: Vector3) -> bool: return offset.length() < .001),
			"Suppressed shots originate at the visible tip")
	actor._request_weapon_module(HK416Model.Module.SUPPRESSOR, false)
	_check(not suppressor.visible and rifle._muzzle.position.is_equal_approx(stock_muzzle)
			and rifle.shot_audio.bus == &"SFX" and rifle.get_shot_noise_scale() == 1.0,
			"Removing the suppressor restores the stock muzzle and noise")
	rifle.restore_travel_state(PistolWeapon.TravelState.new(rifle.kind, starting_ammo, false))
	actor._request_weapon_module(HK416Model.Module.FOREGRIP, false)
	_check_muzzle_attachments(actor, rifle, mount)
	_check_grip_recoil(actor, rifle)
	actor._request_weapon_module(HK416Model.Module.HAND_STOP, true)
	rifle.restore_travel_state(PistolWeapon.TravelState.new(rifle.kind, 0, false))
	var mag := rifle._magazine
	var follower := mag.get_node("Follower") as Node3D
	_check(not follower.visible, "Empty magazine shows its recess")
	var rest := mag.position
	rifle.reload()
	await create_timer(0.34).timeout
	_check(mag.position.y < rest.y - 0.12 and rifle.get_reload_hand_weight() > 0.9, "Magazine clears the well")
	await _wrists(hands, rifle, true, "reload")
	await _photo("reload")
	await create_timer(0.52).timeout
	_check(rifle.ammo == starting_ammo and mag.position.is_equal_approx(rest) and follower.visible, "Reload seats and refills the magazine")
	await _wrists(hands, rifle, false, "after reload")
	await _saved_grip(hands.get_node("Skeleton3D"), rifle.model, "FPS hand stop after reload", HAND_STOP_JOINTS)
	await _check_extended_magazine(actor, rifle, hands)
	_check_hand_stop_timing(actor, rifle, mount)
	var ar_stand := room.get_node("Props/WeaponWall/AR15Pickup") as PistolPickup
	actor._request_weapon_module(HK416Model.Module.SCOPE_2X, true)
	actor._request_weapon_module(HK416Model.Module.FLASH_HIDER, true)
	actor._request_weapon_module(HK416Model.Module.ANGLED_GRIP, true)
	actor._request_weapon_module(HK416Model.Module.EXTENDED_MAGAZINE, true)
	actor._request_weapon_module(HK416Model.Module.LASER, true)
	_check(ar_stand.interact(actor), "Both rifles can be carried together")
	actor._request_weapon_module(HK416Model.Module.LASER, true)
	actor._request_weapon_module(HK416Model.Module.FLASHLIGHT, true)
	var ar15 := ar_stand.weapon as HK416Weapon
	_check(not ar15.model.inspection_mounts.has(&"Side") and not (ar15.model.module_mask & HK416Model.SIDE_MODULES),
			"The AR-15 has no side slot and rejects the side modules")
	if capture:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_key(KEY_T)
		await _frames(2)
		var ar_menu := actor._module_menu as WeaponModulesMenu
		_check(ar_menu.visible and not ar_menu.get_node(^"Overlay/Side").is_visible_in_tree(),
			"The AR-15 inspection menu leaves out the side slot")
		await _photo("ar15-no-side-slot")
		ar_menu.close()
	actor.server_select_quick_slot(1)
	_check(actor._pistol == rifle and rifle.kind == PistolWeapon.Kind.HK416, "Slot 1 cycles back to HK416")
	var scope_loadout := (HK416Model.Module.SCOPE_2X | HK416Model.Module.ANGLED_GRIP
		| HK416Model.Module.FLASH_HIDER | HK416Model.Module.EXTENDED_MAGAZINE | HK416Model.Module.LASER)
	_check(rifle.model.module_mask == scope_loadout and rifle.capture_travel_state().module_mask == scope_loadout, "Selected attachments survive slot changes and travel capture")
	room.play_offline()
	_check(not pickup.taken and rifle.get_parent() == pickup and rifle.model.module_mask == HK416Model.STANDARD,
			"Session reset returns the stock muzzle and default modules to the stand")
	room.queue_free()
	await process_frame
	print("HK416 smoke: %d failures" % failures)
	quit(0 if failures == 0 else 1)


func _check_side_laser(room: Node3D, actor: CharacterBody3D, rifle: HK416Weapon) -> void:
	var laser := rifle.model.get_node(^"SideLaser") as Node3D
	var projector := laser.get_node(^"Projector") as RayCast3D
	var beam := projector.get_node(^"Beam") as MeshInstance3D
	var spot := projector.get_node(^"Spot") as MeshInstance3D
	_check(not projector.has_node(^"AimOverlay"), "The laser has no screen overlay")
	_check(not laser.visible and not projector.is_physics_processing(), "The laser starts off the rifle")
	actor._request_weapon_module(HK416Model.Module.LASER, true)
	_check(laser.is_visible_in_tree() and actor._body_rifle_model.get_node(^"SideLaser").is_visible_in_tree()
		and laser.basis.y.is_equal_approx(Vector3.RIGHT), "The laser mounts vertically on the side in both views")

	var block := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.80, 0.80, 0.035)
	collision.shape = shape
	block.add_child(collision)
	room.add_child(block)
	block.global_transform = projector.global_transform.translated_local(Vector3(0, 0, -1.7))
	if capture:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await physics_frame
	await physics_frame
	var first_hit := projector.get_collision_point()
	_check(projector.get_collider() == block and beam.visible and spot.visible
		and beam.to_global(Vector3.UP * 0.5).distance_to(first_hit) < .01
		and spot.global_position.distance_to(first_hit) < .01,
		"The beam and its glow stop at the visible surface")

	var camera := actor.get_node(^"Camera3D") as Camera3D
	var camera_basis := camera.global_basis
	var muzzle := rifle.model.get_node(^"Muzzle") as Node3D
	var model_rotation := rifle.model.rotation
	rifle.model.rotate_y(0.15)
	await physics_frame
	await physics_frame
	var moved_hit := projector.get_collision_point()
	var beam_end := beam.to_global(Vector3.UP * 0.5)
	_check(camera.global_basis.is_equal_approx(camera_basis) and projector.get_collider() == block
		and moved_hit.distance_to(first_hit) > 0.10 and beam_end.distance_to(moved_hit) < 0.01
		and (beam_end - projector.global_position).normalized().is_equal_approx(-muzzle.global_basis.z.normalized())
		and spot.visible and spot.global_position.distance_to(moved_hit) < 0.01,
		"The beam and glow follow the barrel when it moves with the camera held still")
	rifle.model.rotation = model_rotation
	if capture:
		await _photo("laser-hip-aim")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	block.queue_free()
	actor._request_weapon_module(HK416Model.Module.LASER, false)
	_check(not projector.is_physics_processing() and not beam.visible and not spot.visible,
		"Removing the module stops the beam and its glow")


func _check_side_flashlight(actor: CharacterBody3D, rifle: HK416Weapon) -> void:
	var flashlight := rifle.model.get_node(^"SideFlashlight") as Node3D
	var light := flashlight.get_node(^"Light") as SpotLight3D
	var body_flashlight := actor._body_rifle_model.get_node(^"SideFlashlight") as Node3D
	_check(not light.is_visible_in_tree(), "The flashlight is off before installation")
	actor._request_weapon_module(HK416Model.Module.LASER, true)
	actor._request_weapon_module(HK416Model.Module.FLASHLIGHT, true)
	_check((rifle.model.module_mask & HK416Model.SIDE_MODULES) == HK416Model.Module.FLASHLIGHT
		and not rifle.model.get_node(^"SideLaser").visible,
		"Only the flashlight is active when it replaces the laser")
	_check(light.is_visible_in_tree() and light.shadow_enabled and body_flashlight.is_visible_in_tree()
		and not body_flashlight.get_node(^"Light").is_visible_in_tree(),
		"The owner sees one spotlight and both flashlight models are mounted")
	_check(flashlight.basis.y.is_equal_approx(Vector3.RIGHT)
		and flashlight.position.is_equal_approx(rifle.model.inspection_mounts[&"Side"]),
		"The flashlight shoe faces the rifle's side rail")
	actor._request_weapon_module(HK416Model.Module.FLASHLIGHT, false)
	_check(not flashlight.visible and not light.is_visible_in_tree() and not body_flashlight.visible,
		"Removing the flashlight extinguishes the projection")


func _check_extended_magazine(actor: CharacterBody3D, rifle: HK416Weapon, hands: PistolHands) -> void:
	var magazine := rifle._magazine
	var stock := magazine.get_node("Magazine") as MeshInstance3D
	var extended := magazine.get_node("ExtendedMagazine") as Node3D
	var body_magazine := actor._body_rifle_model.get_node("Model/MagazinePivot") as Node3D
	var rounds := rifle.ammo
	actor._request_weapon_module(HK416Model.Module.EXTENDED_MAGAZINE, true)
	_check(rifle.get_magazine_capacity() == 40 and rifle.ammo == rounds, "Changing capacity preserves the loaded rounds")
	_check(extended.is_visible_in_tree() and not stock.visible and not body_magazine.get_node("Magazine").visible
		and body_magazine.get_node("ExtendedMagazine").is_visible_in_tree(),
		"The extended magazine replaces the stock mesh in both views")
	var state := rifle.capture_travel_state()
	state.ammo = 0
	rifle.restore_travel_state(state)
	rifle.reload()
	await create_timer(0.34).timeout
	_check(magazine.position.y < rifle._magazine_rest.y - 0.12, "The extended magazine follows the reload animation")
	await _wrists(hands, rifle, true, "extended magazine reload")
	await _photo("reload-extended-magazine")
	await create_timer(0.52).timeout
	_check(rifle.ammo == 40 and magazine.position.is_equal_approx(rifle._magazine_rest), "Reload seats a full 40-round magazine")

	rifle.time_since_sprint = INF
	rifle.automatic = true
	rifle.pull_trigger()
	for tick in 200:
		rifle._physics_process(1.0 / 60.0)
	rifle.release_trigger()
	_check(rifle.ammo == 0, "Automatic fire can use the full extended magazine")

	state.ammo = 37
	state.automatic = false
	rifle.restore_travel_state(state)
	rifle.reload()
	await create_timer(0.14).timeout
	actor._request_weapon_module(HK416Model.Module.EXTENDED_MAGAZINE, false)
	_check(rifle.ammo == 30 and rifle.get_magazine_capacity() == 30 and rifle._reload == null
		and magazine.position.is_equal_approx(rifle._magazine_rest) and not extended.visible and stock.visible,
		"Switching back cancels the reload and restores the stock magazine with at most 30 rounds")


func _check_hand_stop_timing(actor: CharacterBody3D, rifle: HK416Weapon, mount: PistolAim) -> void:
	actor._request_weapon_module(HK416Model.Module.HAND_STOP, false)
	mount.reset_aim()
	mount.update_pose(0.15, true)
	var stock_ads := mount._ads_weight
	mount.update_pose(0.1, false)
	var stock_aim_out := mount._ads_weight
	var stock_ticks := _sprint_fire_ticks(actor, rifle)

	actor._request_weapon_module(HK416Model.Module.HAND_STOP, true)
	mount.reset_aim()
	mount.update_pose(0.12, true)
	_check(is_equal_approx(mount._ads_weight, stock_ads), "Hand stop reaches the same ADS blend in 20% less time")
	mount.update_pose(0.1, false)
	_check(is_equal_approx(mount._ads_weight, stock_aim_out), "Hand stop preserves ADS exit timing")
	var hand_stop_ticks := _sprint_fire_ticks(actor, rifle)
	_check(stock_ticks == 20 and hand_stop_ticks == 17,
			"HK416 fires %d ticks after sprinting with the bare handguard and %d with the hand stop" % [stock_ticks, hand_stop_ticks])

	actor._request_weapon_module(HK416Model.Module.HAND_STOP, false)
	mount.reset_aim()
	mount.update_pose(0.15, true)
	_check(is_equal_approx(mount._ads_weight, stock_ads), "Removing the hand stop restores stock ADS timing")
	mount.reset_aim()


func _sprint_fire_ticks(actor: CharacterBody3D, rifle: HK416Weapon) -> int:
	const STEP := 1.0 / 60.0
	var start_position := actor.position
	var state := rifle.capture_travel_state()
	rifle.automatic = true
	rifle._cooldown = 0.0
	actor.set_server_input(Vector2.RIGHT, true, false, actor.rotation.y, 0.0)
	for tick in 4:
		actor._simulate_server_movement(STEP)
	rifle.pull_trigger()
	for tick in 2:
		actor._simulate_server_movement(STEP)
		rifle._physics_process(STEP)
	_check(actor.locomotion_animation == &"Run_loop" and rifle.ammo == state.ammo,
			"HK416 cannot fire during an active sprint")

	actor.set_server_input(Vector2.ZERO, false, false, actor.rotation.y, 0.0)
	var ticks := 0
	while rifle.ammo == state.ammo and ticks < 30:
		actor._simulate_server_movement(STEP)
		rifle._physics_process(STEP)
		ticks += 1
	_check(rifle.ammo == state.ammo - 1, "Held fire resumes as the HK416 becomes ready")
	rifle.release_trigger()
	rifle.restore_travel_state(state)
	actor.position = start_position
	return ticks


func _check_scope_feed(ocular: MagnifiedSight, mount: PistolAim, camera: Camera3D, magnification: float, label: String) -> void:
	_check(is_equal_approx(camera.fov, mount._base_fov), label + " leaves the peripheral field of view at its normal value")
	_check(is_instance_valid(ocular._scope_camera), label + " renders a separate view through the ocular")
	if not is_instance_valid(ocular._scope_camera):
		return
	var depth := -camera.to_local(ocular.global_position).z
	var lens_half_span := (ocular.mesh as QuadMesh).size.y / (2.0 * depth)
	var zoom := lens_half_span / tan(deg_to_rad(ocular._scope_camera.fov * 0.5))
	_check(absf(zoom - magnification) < .005 and ocular._feed.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"%s magnifies only the lens by %.0f×" % [label, magnification])
	_check(ocular._scope_camera.get_world_3d() == camera.get_world_3d()
			and ocular._scope_camera.global_position.is_equal_approx(camera.get_camera_transform().origin)
			and (ocular._scope_camera.cull_mask & (PlayerViewLayers.FIRST_PERSON | PlayerViewLayers.EXTERNAL_BODY)) == 0,
			label + " reads from the player's eye in the same world")


func _photo_scope(room: Node3D, camera: Camera3D, label: String) -> void:
	if not capture:
		return
	var camera_basis := camera.basis
	var target := room.get_node("Props/WeaponWall/HK416Label") as Label3D
	camera.look_at(target.global_position)
	await _frames(2)
	await _photo(label)
	camera.basis = camera_basis


func _check_muzzle_attachments(actor: CharacterBody3D, rifle: HK416Weapon, mount: PistolAim) -> void:
	var stock_volume := rifle.shot_audio.volume_db
	var stock := _sample_recoil(rifle)
	var stock_flash := rifle._flash._light.light_energy
	actor._request_weapon_module(HK416Model.Module.SUPPRESSOR, true)
	actor._request_weapon_module(HK416Model.Module.MUZZLE_BRAKE, true)
	var brake := rifle.model.get_node("MuzzleBrake") as Node3D
	var tip := brake.get_node("Tip") as Marker3D
	_check((rifle.model.module_mask & HK416Model.MUZZLES) == HK416Model.Module.MUZZLE_BRAKE
			and brake.is_visible_in_tree() and actor._body_rifle_model.get_node("MuzzleBrake").visible
			and not rifle.model.get_node("Suppressor").visible and not rifle.model.get_node("Model/MuzzleDevice").visible,
			"Muzzle brake replaces the suppressor in both views")
	_check(rifle._muzzle.global_position.is_equal_approx(tip.global_position)
			and mount._muzzle_point.is_equal_approx(rifle.motion.to_local(tip.global_position)),
			"Muzzle brake tip drives the shot origin and obstacle probe")
	var equipped := _sample_recoil(rifle)
	_check(equipped.lift.is_equal_approx(stock.lift * 0.8) and equipped.pitch.is_equal_approx(stock.pitch * 0.8)
			and equipped.camera.is_equal_approx(stock.camera * 0.8) and equipped.aim.is_equal_approx(stock.aim * 0.8),
			"Muzzle brake cuts recoil in all axes by 20%")
	_check(rifle.shot_audio.playing and rifle.shot_audio.bus == &"SFX"
			and is_equal_approx(rifle.shot_audio.volume_db, stock_volume + 4.0)
			and is_equal_approx(rifle.get_shot_noise_scale(), 1.3)
			and rifle._flash.visible and rifle._flash._light.light_energy > stock_flash,
			"Muzzle brake fires louder, alerts farther and makes a brighter flash")
	actor._request_weapon_module(HK416Model.Module.COMPENSATOR, true)
	var compensator := rifle.model.get_node("Compensator") as Node3D
	var compensator_tip := compensator.get_node("Tip") as Marker3D
	_check((rifle.model.module_mask & HK416Model.MUZZLES) == HK416Model.Module.COMPENSATOR
			and compensator.is_visible_in_tree() and actor._body_rifle_model.get_node("Compensator").visible and not brake.visible
			and rifle._muzzle.global_position.is_equal_approx(compensator_tip.global_position)
			and mount._muzzle_point.is_equal_approx(rifle.motion.to_local(compensator_tip.global_position)),
			"Compensator replaces the muzzle brake in both views and moves the muzzle point")
	var compensated := _sample_recoil(rifle)
	_check(compensated.lift.is_equal_approx(stock.lift * Vector3(1.0, 0.7, 1.0))
			and compensated.pitch.is_equal_approx(stock.pitch * Vector3(0.7, 1.0, 1.0))
			and compensated.camera.is_equal_approx(stock.camera * Vector3(0.7, 1.0, 1.0))
			and compensated.aim.is_equal_approx(stock.aim * Vector2(1.0, 0.7)),
			"Compensator cuts only vertical recoil by 30%")
	_check(rifle.shot_audio.playing and rifle.shot_audio.bus == &"SFX" and rifle.shot_audio.volume_db == stock_volume
			and rifle.get_shot_noise_scale() == 1.0 and rifle._flash._light.light_energy == stock_flash,
			"Compensator uses the stock shot volume, noise radius and flash")
	actor._request_weapon_module(HK416Model.Module.FLASH_HIDER, true)
	var flash_hider := rifle.model.get_node("FlashHider") as Node3D
	var flash_hider_tip := flash_hider.get_node("Tip") as Marker3D
	_check((rifle.model.module_mask & HK416Model.MUZZLES) == HK416Model.Module.FLASH_HIDER
			and flash_hider.is_visible_in_tree() and actor._body_rifle_model.get_node("FlashHider").visible and not compensator.visible
			and rifle._muzzle.global_position.is_equal_approx(flash_hider_tip.global_position)
			and mount._muzzle_point.is_equal_approx(rifle.motion.to_local(flash_hider_tip.global_position)),
			"Flash hider replaces the compensator in both views and moves the muzzle point")
	_check(not rifle._flash.is_visible_in_tree(), "Equipping the flash hider clears the previous flash")
	var hidden_flash := _sample_recoil(rifle)
	_check(hidden_flash.lift.is_equal_approx(stock.lift * 0.9) and hidden_flash.pitch.is_equal_approx(stock.pitch * 0.9)
			and hidden_flash.camera.is_equal_approx(stock.camera * 0.9) and hidden_flash.aim.is_equal_approx(stock.aim * 0.9),
			"Flash hider cuts recoil in all axes by 10%")
	_check(not rifle._flash.is_visible_in_tree() and rifle.shot_audio.playing and rifle.shot_audio.bus == &"SFX"
			and rifle.shot_audio.volume_db == stock_volume and rifle.get_shot_noise_scale() == 1.0,
			"Flash hider removes the flash and uses the stock shot volume and noise radius")
	actor._request_weapon_module(HK416Model.Module.SUPPRESSOR, true)
	_check((rifle.model.module_mask & HK416Model.MUZZLES) == HK416Model.Module.SUPPRESSOR
			and not flash_hider.visible and rifle.motion.recoil_scale == Vector2.ONE
			and rifle.shot_audio.volume_db == stock_volume and rifle.shot_audio.bus == &"SuppressedShots",
			"Switching to the suppressor removes the flash hider effects")
	actor._request_weapon_module(HK416Model.Module.SUPPRESSOR, false)


func _check_grip_recoil(actor: CharacterBody3D, rifle: HK416Weapon) -> void:
	var stock := _sample_recoil(rifle)
	actor._request_weapon_module(HK416Model.Module.FOREGRIP, true)
	var vertical := _sample_recoil(rifle)
	_check(vertical.lift.is_equal_approx(stock.lift * Vector3(1.0, 0.7, 1.0))
			and vertical.pitch.is_equal_approx(stock.pitch * Vector3(0.7, 1.0, 1.0))
			and vertical.camera.is_equal_approx(stock.camera * Vector3(0.7, 1.0, 1.0))
			and vertical.aim.is_equal_approx(stock.aim * Vector2(1.0, 0.7)),
			"Vertical foregrip cuts vertical recoil by 30%")
	actor._request_weapon_module(HK416Model.Module.ANGLED_GRIP, true)
	var grip := rifle.model.get_node("AngledForegrip") as Node3D
	_check(grip.is_visible_in_tree() and actor._body_rifle_model.get_node("AngledForegrip").visible
			and not rifle.model.get_node("Model/VerticalForegrip").visible
			and rifle.left_hand_grip.transform.is_equal_approx(rifle.model.get_node("AngledGripPose").transform),
			"Angled foregrip replaces the vertical grip and moves the support wrist in both views")
	var angled := _sample_recoil(rifle)
	_check(angled.lift.is_equal_approx(stock.lift) and angled.pitch.is_equal_approx(stock.pitch * Vector3(1.0, 0.8, 0.8))
			and angled.camera.is_equal_approx(stock.camera * Vector3(1.0, 0.8, 0.8))
			and angled.aim.is_equal_approx(stock.aim * Vector2(0.8, 1.0)),
			"Angled foregrip cuts horizontal recoil by 20%")
	actor._request_weapon_module(HK416Model.Module.MUZZLE_BRAKE, true)
	var combined := _sample_recoil(rifle)
	_check(combined.lift.is_equal_approx(stock.lift * 0.8)
			and combined.pitch.is_equal_approx(stock.pitch * Vector3(0.8, 0.64, 0.64))
			and combined.aim.is_equal_approx(stock.aim * Vector2(0.64, 0.8)),
			"Angled grip and the muzzle brake multiply their recoil bonuses")
	actor._request_weapon_module(HK416Model.Module.MUZZLE_BRAKE, false)


func _sample_recoil(rifle: HK416Weapon) -> Dictionary:
	var motion := rifle.motion
	motion.reset()
	motion._recoil_random.seed = 416
	rifle._reset_spray()
	rifle._cooldown = 0.0
	rifle.pull_trigger()
	rifle.release_trigger()
	rifle._physics_process(1.0 / 60.0)
	rifle._physics_process(1.0 / 60.0)
	return {"lift": motion._recoil.position.velocity, "pitch": motion._recoil.rotation.velocity,
			"camera": motion._camera_recoil.velocity, "aim": motion.aim_recoil}


func _saved_grip(sk: Skeleton3D, gun: Node3D, label: String, samples: Dictionary = VERTICAL_GRIP_JOINTS) -> void:
	var errors: Array[float] = []
	sk.skeleton_updated.connect(func():
		for joint: StringName in samples:
			var pos := sk.to_global(sk.get_bone_global_pose(sk.find_bone(joint)).origin)
			errors.append(gun.to_local(pos).distance_to(samples[joint]))
	, CONNECT_ONE_SHOT)
	await _frames(2)
	_check(errors.size() == samples.size() and errors.max() < .001,
			"%s elbow and fingers match the Blender grip (max error %s m)" % [label, errors.max()])


func _check_wrapped_fingers(sk: Skeleton3D, gun: Node3D, label: String) -> void:
	var points: Dictionary[StringName, Vector3] = {}
	sk.skeleton_updated.connect(func() -> void:
		for joint: StringName in [&"LeftThumbProximal", &"LeftThumbDistal", &"LeftMiddleIntermediate", &"LeftMiddleDistal"]:
			var position := sk.get_bone_global_pose(sk.find_bone(joint)).origin
			points[joint] = gun.to_local(sk.to_global(position))
	, CONNECT_ONE_SHOT)
	await _frames(2)
	if points.size() != 4:
		_check(false, "%s support fingers are posed" % label)
		return
	var thumb_tip := points[&"LeftThumbDistal"]
	var thumb_axis := (thumb_tip - points[&"LeftThumbProximal"]).normalized()
	_check(thumb_axis.dot(Vector3.FORWARD) > .85 and absf(thumb_tip.x) < .045 and thumb_tip.y > .048,
			"%s thumb points forward near the handguard (%s at %s)" % [label, thumb_axis, thumb_tip])
	_check(points[&"LeftMiddleDistal"].x < points[&"LeftMiddleIntermediate"].x - .005,
			"%s fingers curl inward around the grip" % label)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)


func _click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event, true)


func _wrists(hands: PistolHands, rifle: AR15Weapon, reloading: bool, label: String, inspecting_from: Camera3D = null) -> void:
	var sk := hands.get_node("Skeleton3D") as Skeleton3D
	var errors: Array[float] = []
	sk.skeleton_updated.connect(func() -> void:
		for side in ["Right", "Left"]:
			var wrist := sk.to_global(sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin)
			if side == "Left" and inspecting_from != null:
				_check(inspecting_from.is_position_behind(wrist) or inspecting_from.unproject_position(wrist).y > root.get_visible_rect().end.y,
						"The support hand moves below the inspection view")
				continue
			var target := rifle.right_hand_grip.global_position
			if side == "Left":
				target = rifle.get_reload_hand_target().origin if reloading else rifle.left_hand_grip.global_position
			errors.append(wrist.distance_to(target))
	, CONNECT_ONE_SHOT)
	await _frames(2)
	var expected := 1 if inspecting_from != null else 2
	_check(errors.size() == expected and errors.max() < .015, "%s wrist errors (m) %s" % [label, errors])
