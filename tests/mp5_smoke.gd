extends SceneTree
## Run at --fixed-fps 60. Add -- --capture with a renderer for review views.

const MP5 := preload("res://assets/weapons/mp5/mp5_model.tscn")
const MP5_LOCOMOTION := preload("res://assets/weapons/mp5/locomotion.tres")
const RACK := ^"Props/SMGWeaponWall"
const PICKUP := ^"UpperRight/PickupAnchor/MP5Pickup"
const REPORT := "res://reports/mp5/"
const SIDE_SLOT := ^"AccessoryMounts/Side"
const LEFT_RAIL := ^"AccessoryMounts/LeftRail"
const OPTIC_PATHS := {
	HK416Model.Module.HOLOGRAPHIC: ^"MountParts/HolographicSight",
	HK416Model.Module.REFLEX: ^"ReflexSight",
	HK416Model.Module.SCOPE_2X: ^"Scope2X",
}
const STUDIO_LOADOUT := HK416Model.Module.FOREGRIP | HK416Model.Module.REFLEX | HK416Model.Module.SUPPRESSOR

var _failures := 0
var _capture := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		_failures += 1
		push_error(label)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _photo(name: String) -> void:
	if not _capture:
		return
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(REPORT + name + ".png") == OK, "Captured " + name)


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
	var rack := room.get_node(RACK) as Node3D
	var pickup := rack.get_node(PICKUP) as PistolPickup
	var weapon := pickup.weapon as MP5Weapon
	var vector := rack.get_node(^"UpperLeft/PickupAnchor/VectorPickup") as PistolPickup
	var rest := pickup.global_transform
	var player := room.get_node(^"TestPlayer") as CharacterBody3D
	var camera := player.get_node(^"Camera3D") as Camera3D
	var mount := camera.get_node(^"PistolMount") as PistolAim
	player.set_physics_process(false)
	player.set_process(false)
	player.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_check(room._weapon_stands.has(pickup) and room._weapon_stands.has(vector), "Both SMGs register in adjacent bays")
	_check(PistolWeapon.is_smg(weapon.kind) and weapon.profile.weapon_id == &"mp5"
		and weapon.ammo == 30, "MP5 loads its own gameplay profile")
	var model := weapon.model
	for part: String in ["Receiver", "Handguard", "Grip", "FrontSight", "RearSight",
			"MuzzleAssembly", "Stock", "MagazinePivot", "ChargingHandle", "Selector", "Bolt", "Trigger"]:
		_check(model.get_node_or_null("Model/" + part) is MeshInstance3D, "Separate mesh " + part)
	var mounts := model.get_node(^"AccessoryMounts")
	_check(mounts.get_child_count() == 5 and weapon.get_module_mask() == 0
		and not model.get_node(^"Suppressor").visible and not model.get_node(^"MountParts/VerticalForegrip").visible
		and not model.get_node(^"AccessoryMounts/Side/SideFlashlight").visible
		and not model.get_node(^"AccessoryMounts/LeftRail/SideLaser").visible,
		"MP5 has empty rail and muzzle mounts in the stock configuration")
	for path: NodePath in OPTIC_PATHS.values():
		_check(not (model.get_node(path) as Node3D).visible, "Stock MP5 hides %s" % path)
	var barrel := model.get_node(^"Model/MuzzleAssembly") as MeshInstance3D
	_check(absf(weapon.get_view_muzzle().to_local(barrel.to_global(
		Vector3(0, 0, barrel.get_aabb().position.z))).z) < 0.0005, "Muzzle marker aligns with the mesh")

	if _capture:
		room.get_node(^"HUD").hide()
		player.global_position = rack.global_position + Vector3(0, -1.468, 2.18)
		camera.look_at(rack.global_position + Vector3.UP * 0.05)
		await _frames(6)
		await _photo("rack")
	player.global_position = Vector3(rest.origin.x, 0, rest.origin.z + 1.35)
	camera.look_at(rest.origin)
	await physics_frame
	await physics_frame
	player._request_interaction()
	_check(pickup.taken and weapon.is_active() and weapon.get_parent() == mount, "E equips MP5 from the rack")
	if not weapon.is_active():
		quit(1)
		return
	await _frames(3)
	_check(player._body_mp5_model.is_visible_in_tree() and not player._body_vector_model.is_visible_in_tree()
		and (player._pistol_hands as PistolHands).visible, "MP5 has the correct body model and first-person hands")

	player.global_position = Vector3(1.2, 0, 6)
	player.rotation = Vector3.ZERO
	player._look_pitch = 0.0
	mount.reset_aim()
	camera.rotation = Vector3.ZERO
	player.set_process(true)
	player.locomotion_animation = &"Idle_loop"
	await _frames(6)
	var authored_pose := MP5_LOCOMOTION.get_animation(&"Idle")
	var body_model := player._body_mp5_model as Node3D
	var body_skeleton := player._skeleton as Skeleton3D
	_check(player._character_animation_player.current_animation == &"mp5/Idle"
		and _matches_pose(body_skeleton, authored_pose, "LeftUpperArm")
		and _matches_pose(body_skeleton, authored_pose, "RightLowerArm")
		and _matches_pose(body_skeleton, authored_pose, "RightLittleProximal"),
		"Idle uses the edited Blender arm and finger pose")
	await _check_body_grip(body_skeleton, body_model, "when idle")
	if _capture:
		await _body_photo(room, player, camera, body_model)
	player.locomotion_animation = &"Walk_loop"
	await _frames(2)
	var foot := body_skeleton.find_bone(&"RightFoot")
	var first_step := body_skeleton.get_bone_pose_rotation(foot)
	await _frames(14)
	_check(player._character_animation_player.current_animation == &"mp5/Walk"
		and first_step.angle_to(body_skeleton.get_bone_pose_rotation(foot)) > 0.02
		and _matches_pose(body_skeleton, authored_pose, "LeftUpperArm")
		and _matches_pose(body_skeleton, authored_pose, "RightLittleProximal"),
		"Walking animates the legs and retains the edited arms and fingers")
	await _check_body_grip(body_skeleton, body_model, "while walking")
	player.locomotion_animation = &"Idle_loop"
	player.set_process(false)
	mount.reset_aim()
	var hands := player._pistol_hands as PistolHands
	_check_cuff_mesh(hands)
	for frame in 20:
		mount.update_pose(1.0 / 60, false)
		hands.follow(weapon)
		await process_frame
	_check(_matches_pose(hands._skeleton, authored_pose, "RightLittleProximal")
		and _matches_pose(hands._skeleton, authored_pose, "LeftMiddleIntermediate"),
		"First-person hands use the edited Blender finger pose")
	await _check_support_elbow(hands._skeleton, camera, "hip")
	await _photo("hip")
	await _check_turning_grip(hands, mount, camera, weapon)
	for frame in 45:
		mount.update_pose(1.0 / 60, true)
		hands.follow(weapon)
		await process_frame
	var front := model.get_node(^"FrontSightPost") as Marker3D
	var rear_position := camera.to_local(weapon.iron_sight.global_position)
	var front_position := camera.to_local(front.global_position)
	var stock_position := camera.to_local(weapon.motion.to_global(weapon.motion.stock_rear_point))
	_check(Vector2(rear_position.x, rear_position.y).length() < 0.001
		and Vector2(front_position.x, front_position.y).length() < 0.001
		and front_position.z < rear_position.z and stock_position.z < -camera.near - 0.03,
		"ADS centers both sights and leaves stock clearance")
	var wrist_errors: Array[float] = []
	var skeleton := hands._skeleton
	skeleton.skeleton_updated.connect(func() -> void:
		wrist_errors.append(_wrist_error(skeleton, &"RightHand", weapon.right_hand_grip))
		wrist_errors.append(_wrist_error(skeleton, &"LeftHand", weapon.left_hand_grip))
	, CONNECT_ONE_SHOT)
	for frame in 2:
		hands.follow(weapon)
		await process_frame
	_check(wrist_errors.size() == 2 and wrist_errors.max() < 0.015,
		"Rendered wrist poses stay on the grips during ADS (%s m)" % [wrist_errors])
	await _check_support_elbow(skeleton, camera, "ADS")
	await _photo("ads")
	await _check_modules(player, weapon, hands, mount, camera)
	await _check_side_modules(room, player, weapon, hands, mount)

	player.global_position.y = 30.0
	var fired: Array[Vector3] = []
	weapon.shot_fired.connect(func(origin: Vector3) -> void: fired.append(origin))
	weapon.pull_trigger()
	await _frames(2)
	mount.update_pose(1.0 / 60, false)
	_check(weapon._bolt.position.z > weapon._bolt_rest.z and weapon._flash.visible
		and weapon.motion.get_recoil_translation().z > 0.0, "The shared recoil spring, flash and bolt respond to a shot")
	await _frames(14)
	weapon.release_trigger()
	_check(weapon.ammo == 29 and fired.size() == 1, "Semi-auto fires only once per press")
	mount.update_pose(1.0 / 60, false)
	var magazine := model.get_node(^"Model/MagazinePivot") as Node3D
	var seated := magazine.position
	weapon.reload()
	await _frames(21)
	_check(magazine.position.y < seated.y - 0.10 and weapon.get_reload_hand_weight() > 0.9
		and weapon.ammo == 29, "Reload moves the magazine and support hand before restoring ammunition")
	await _frames(40)
	_check(weapon.ammo == 30 and magazine.position.is_equal_approx(seated), "Reload seats and refills the magazine")
	var selector := model.get_node(^"Model/Selector") as Node3D
	_check(weapon.toggle_automatic() and not is_zero_approx(selector.rotation.x), "Automatic mode moves the selector")
	weapon.pull_trigger()
	await _frames(16)
	weapon.release_trigger()
	var remaining := weapon.ammo
	_check(remaining < 29 and fired.size() == 31 - remaining, "Automatic mode uses the shared shot cadence")

	player.server_set_weapon_module(HK416Model.Module.SUPPRESSOR, true)
	_check(vector.interact(player) and vector.weapon.get_module_mask() == 0, "Vector keeps its own fit")
	player.server_select_quick_slot(1)
	_check(player._pistol == weapon and weapon.ammo == remaining and weapon.automatic
		and weapon.get_module_mask() == HK416Model.Module.SUPPRESSOR,
		"Slot 1 cycles from Vector to MP5 and retains MP5's magazine, fire mode and suppressor")
	var state: PistolWeapon.TravelState = player.capture_travel_weapon()
	_check(state.kind == PistolWeapon.Kind.MP5 and state.ammo == remaining and state.automatic
		and state.module_mask == HK416Model.Module.SUPPRESSOR,
		"Travel records the MP5 state")
	_check(room.restart_round(), "Round restart accepts the MP5 rack slot")
	await _frames(4)
	var restored := room.get_node(RACK).get_node(PICKUP) as PistolPickup
	_check(not restored.taken and restored.global_transform.is_equal_approx(rest)
		and (restored.weapon as MP5Weapon).ammo == 30 and restored.weapon.get_module_mask() == 0,
		"Restart restores a stock MP5 to the rack")
	room.queue_free()
	await process_frame
	if _capture:
		await _studio()
	print("MP5 smoke: ", "PASS" if _failures == 0 else "FAIL")
	quit(0 if _failures == 0 else 1)


func _wrist_error(skeleton: Skeleton3D, bone: StringName, grip: Marker3D) -> float:
	var wrist := skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	return skeleton.to_global(wrist.origin).distance_to(grip.global_position)


func _check_modules(player: CharacterBody3D, weapon: MP5Weapon, hands: PistolHands,
		mount: PistolAim, camera: Camera3D) -> void:
	var model := weapon.model
	var body := player._body_mp5_model as SMGModel
	var handguard := weapon.left_hand_grip.transform
	var menu := preload("res://scenes/ui/weapon_modules.tscn").instantiate() as WeaponModulesMenu
	player.add_child(menu)
	menu.module_selected.connect(player._request_weapon_module)
	menu.open(weapon, camera, null)
	_check(menu._slots.size() == 4 and menu._slots_by_flag.size() == 7
		and weapon.get_available_modules() == (SMGModel.STANDARD_MODULES | HK416Model.SIDE_MODULES),
		"MP5 menu offers the three optics, grip, suppressor, flashlight and laser")
	var side_slot: int = menu._slots_by_flag.get(HK416Model.Module.LASER, -1)
	_check(side_slot >= 0 and menu._slots_by_flag.get(HK416Model.Module.FLASHLIGHT, -2) == side_slot,
		"Flashlight and laser share the side slot")
	if side_slot >= 0:
		menu._choose_option(side_slot, HK416Model.Module.LASER)
		_check(weapon.get_module_mask() == HK416Model.Module.LASER
			and menu._mount_position(&"Side") == model.get_node(LEFT_RAIL).position,
			"Menu equips the laser and points to the left rail")
		menu._choose_option(side_slot, HK416Model.Module.FLASHLIGHT)
		_check(weapon.get_module_mask() == HK416Model.Module.FLASHLIGHT
			and menu._mount_position(&"Side") == model.get_node(SIDE_SLOT).position,
			"Menu replaces the laser with the flashlight on the right rail")
		menu._choose_option(side_slot, 0)
	for flag: int in [HK416Model.Module.FOREGRIP, HK416Model.Module.SUPPRESSOR, HK416Model.Module.HOLOGRAPHIC]:
		if menu._slots_by_flag.has(flag):
			menu._choose_option(menu._slots_by_flag[flag], flag)
	mount.inspecting_weapon = true
	await _view_frames(30, weapon, hands, mount, false)
	await _photo("modules-menu")
	menu.close()
	menu.queue_free()
	mount.inspecting_weapon = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mount.reset_aim()
	var loadout := HK416Model.Module.FOREGRIP | HK416Model.Module.SUPPRESSOR | HK416Model.Module.HOLOGRAPHIC
	_check(weapon.get_module_mask() == loadout and body.module_mask == loadout,
		"Menu changes reach both MP5 models")
	for flag: int in [HK416Model.Module.ACOG, HK416Model.Module.FLASH_HIDER, HK416Model.Module.ANGLED_GRIP]:
		player.server_set_weapon_module(flag, true)
	_check(weapon.get_module_mask() == loadout, "Host rejects unsupported MP5 attachments")
	_check(weapon.left_hand_grip.transform.is_equal_approx(model.get_node(^"VerticalGripPose").transform)
		and is_equal_approx(weapon.motion.recoil_scale.y, 0.7), "Vertical grip moves the hand and reduces vertical recoil")
	weapon._show_muzzle_flash()
	_check(weapon.shot_audio.bus == &"SuppressedShots" and weapon.get_shot_noise_scale() == PistolWeapon.SUPPRESSED_NOISE_SCALE
		and weapon.get_view_muzzle().global_position.is_equal_approx(model.get_node(^"Suppressor/Tip").global_position)
		and not weapon._flash.visible and weapon._bolt.position.z > weapon._bolt_rest.z,
		"Suppressor moves the muzzle, quiets firing and hides the flash while the action cycles")
	await _view_frames(30, weapon, hands, mount, false)
	var errors: Array[float] = []
	hands._skeleton.skeleton_updated.connect(func() -> void:
		errors.append(_wrist_error(hands._skeleton, &"LeftHand", weapon.left_hand_grip))
	, CONNECT_ONE_SHOT)
	await _view_frames(2, weapon, hands, mount, false)
	_check(errors.size() == 1 and errors[0] < 0.015, "View support wrist reaches the vertical grip (%s m)" % [errors])
	await _check_body_grip(player._skeleton as Skeleton3D, body, "with the vertical grip")
	for optic: int in OPTIC_PATHS:
		player.server_set_weapon_module(optic, true)
		await _view_frames(48, weapon, hands, mount, true)
		var sight := camera.to_local(weapon.get_ads_sight().global_position)
		var stock := camera.to_local(weapon.motion.to_global(weapon.motion.stock_rear_point))
		var path: NodePath = OPTIC_PATHS[optic]
		_check((model.module_mask & SMGModel.OPTICS) == optic and model.get_node(path).visible
			and body.get_node(path).visible and Vector2(sight.x, sight.y).length() < 0.002
			and stock.z < -camera.near - 0.03, "Optic %d centers in both views with stock clearance" % optic)
		await _photo("module-optic-%d" % optic)
	_check(model.scope.is_processing() and model.scope.magnification == 2.0, "The 2x scope renders its magnified view")
	for flag: int in [HK416Model.Module.SCOPE_2X, HK416Model.Module.SUPPRESSOR, HK416Model.Module.FOREGRIP]:
		player.server_set_weapon_module(flag, false)
	_check(body.module_mask == 0 and model.module_mask == 0 and not model.scope.is_processing()
		and weapon.left_hand_grip.transform.is_equal_approx(handguard)
		and weapon.get_view_muzzle().position.is_equal_approx(model.stock_muzzle_position)
		and weapon.shot_audio.bus == &"SFX", "Removing the modules restores stock MP5")
	mount.reset_aim()


func _check_side_modules(room: Node3D, player: CharacterBody3D, weapon: MP5Weapon,
		hands: PistolHands, mount: PistolAim) -> void:
	var side := weapon.model.get_node(SIDE_SLOT) as Marker3D
	var body_side := player._body_mp5_model.get_node(SIDE_SLOT) as Marker3D
	var rail := weapon.model.get_node(LEFT_RAIL) as Marker3D
	var body_rail := player._body_mp5_model.get_node(LEFT_RAIL) as Marker3D
	var laser := rail.get_node(^"SideLaser") as Node3D
	var projector := laser.get_node(^"Projector") as RayCast3D
	var beam := projector.get_node(^"Beam") as MeshInstance3D
	var spot := projector.get_node(^"Spot") as MeshInstance3D
	var flashlight := side.get_node(^"SideFlashlight") as Node3D
	var light := flashlight.get_node(^"Light") as SpotLight3D
	_check(not projector.is_physics_processing() and not light.is_visible_in_tree(), "Stock MP5 projects neither effect")
	player._request_weapon_module(HK416Model.Module.LASER, true)
	await _view_frames(25, weapon, hands, mount, false)
	_check(laser.is_visible_in_tree() and body_rail.get_node(^"SideLaser").is_visible_in_tree()
		and rail.position.x < 0.0 and (rail.basis * laser.basis.y).is_equal_approx(Vector3.RIGHT)
		and not body_rail.get_node(^"SideLaser/Projector").is_physics_processing(),
		"MP5 laser rides the left rail and the owner uses one projector")

	var panel := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.45, 0.9, 0.04)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	panel.add_child(collider)
	if _capture:
		var preview := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = shape.size
		preview.mesh = box
		var finish := StandardMaterial3D.new()
		finish.albedo_color = Color("#465260")
		finish.roughness = 0.9
		preview.material_override = finish
		panel.add_child(preview)
	room.add_child(panel)
	panel.global_transform = projector.global_transform.translated_local(Vector3(0, 0, -1.85))
	await physics_frame
	await physics_frame
	var first_hit := projector.get_collision_point()
	_check(projector.get_collider() == panel and beam.visible and spot.visible
		and beam.to_global(Vector3.UP * 0.5).distance_to(first_hit) < 0.01
		and spot.global_position.distance_to(first_hit) < 0.01, "MP5 beam and dot stop on the surface")
	await _photo("side-laser")

	mount.apply_look(Vector2(-0.12, 0.0), false)
	await _view_frames(23, weapon, hands, mount, false)
	var hit := projector.get_collision_point()
	_check(projector.get_collider() == panel and hit.distance_to(first_hit) > 0.10
		and (hit - projector.global_position).normalized().is_equal_approx(-weapon.get_view_muzzle().global_basis.z.normalized())
		and spot.global_position.distance_to(hit) < 0.01, "The laser follows the MP5 as it turns")

	player._request_weapon_module(HK416Model.Module.FLASHLIGHT, true)
	_check(weapon.get_module_mask() == HK416Model.Module.FLASHLIGHT and not laser.visible
		and not projector.is_physics_processing() and not beam.visible and not spot.visible,
		"The flashlight replaces and switches off the laser")
	_check(light.is_visible_in_tree() and light.shadow_enabled
		and light.global_basis.z.is_equal_approx(weapon.get_view_muzzle().global_basis.z)
		and side.position.x > 0.0 and (side.basis * flashlight.basis.y).is_equal_approx(Vector3.LEFT)
		and body_side.get_node(^"SideFlashlight").is_visible_in_tree()
		and not body_side.get_node(^"SideFlashlight/Light").is_visible_in_tree(),
		"Only the owner's MP5 spotlight illuminates the scene")
	await _photo("side-flashlight")
	player._request_weapon_module(HK416Model.Module.FLASHLIGHT, false)
	_check(not flashlight.visible and not light.is_visible_in_tree() and player.mp5_modules == 0,
		"Removing the flashlight turns off the light")
	panel.queue_free()
	mount.reset_aim()


func _view_frames(count: int, weapon: MP5Weapon, hands: PistolHands, mount: PistolAim, aiming: bool) -> void:
	for frame in count:
		mount.update_pose(1.0 / 60, aiming)
		hands.follow(weapon, mount.get_pullback(), mount.get_inspection_weight())
		await process_frame


func _check_cuff_mesh(hands: PistolHands) -> void:
	var skeleton := hands._skeleton
	for side: String in ["Left", "Right"]:
		var wrist := skeleton.get_bone_global_rest(skeleton.find_bone(side + "Hand")).origin
		var original := _cuff_triangle_count(hands._body_sweater.mesh, wrist)
		var view := _cuff_triangle_count(hands._sleeves.mesh, wrist)
		_check(original > 0 and view == original, "%s view sleeve retains all %d cuff triangles (%d found)"
			% [side, original, view])


func _cuff_triangle_count(mesh: Mesh, wrist: Vector3) -> int:
	const CUFF_RADIUS := 0.06
	var count := 0
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for triangle in range(0, indices.size(), 3):
			if (vertices[indices[triangle]].distance_squared_to(wrist) <= CUFF_RADIUS * CUFF_RADIUS
					and vertices[indices[triangle + 1]].distance_squared_to(wrist) <= CUFF_RADIUS * CUFF_RADIUS
					and vertices[indices[triangle + 2]].distance_squared_to(wrist) <= CUFF_RADIUS * CUFF_RADIUS):
				count += 1
	return count


func _check_support_elbow(skeleton: Skeleton3D, camera: Camera3D, pose: String) -> void:
	var forearms: Array[Vector3] = []
	skeleton.skeleton_updated.connect(func() -> void:
		var wrist := skeleton.get_bone_global_pose(skeleton.find_bone(&"LeftHand")).origin
		var elbow := skeleton.get_bone_global_pose(skeleton.find_bone(&"LeftLowerArm")).origin
		forearms.append(camera.global_basis.inverse() * skeleton.global_basis * (wrist - elbow))
	, CONNECT_ONE_SHOT)
	await _frames(2)
	_check(forearms.size() == 1 and forearms[0].y > 0.08 and forearms[0].z < -0.08,
		"The support elbow stays below and behind the wrist in %s (%s m)" % [pose, forearms])


func _check_turning_grip(hands: PistolHands, mount: PistolAim, camera: Camera3D, weapon: MP5Weapon) -> void:
	var skeleton := hands._skeleton
	var wrist := skeleton.find_bone(&"RightHand")
	var elbow := skeleton.find_bone(&"RightLowerArm")
	var samples: Array[Vector2] = []
	var sample := func() -> void:
		var wrist_position := skeleton.to_global(skeleton.get_bone_global_pose(wrist).origin)
		var elbow_position := skeleton.to_global(skeleton.get_bone_global_pose(elbow).origin)
		samples.append(Vector2((camera.to_local(wrist_position) - camera.to_local(elbow_position)).y,
			wrist_position.distance_to(weapon.right_hand_grip.global_position)))
	skeleton.skeleton_updated.connect(sample)
	for direction: float in [1.0, -1.0]:
		mount.reset_aim()
		for frame in 24:
			if frame < 14:
				mount.apply_look(Vector2(deg_to_rad(direction * 4.0), deg_to_rad(direction * 0.4)), false)
			mount.update_pose(1.0 / 60, false)
			hands.follow(weapon)
			await process_frame
			if frame == 8:
				await _photo("turn-left" if direction > 0 else "turn-right")
	skeleton.skeleton_updated.disconnect(sample)
	var clearance := INF
	var wrist_error := 0.0
	for hit: Vector2 in samples:
		clearance = minf(clearance, hit.x)
		wrist_error = maxf(wrist_error, hit.y)
	_check(samples.size() >= 48 and clearance > 0.08 and wrist_error < 0.015,
		"Turning both ways keeps the right elbow below the wrist and the hand on the grip (%.3f m, %.3f m)"
		% [clearance, wrist_error])
	mount.reset_aim()


func _matches_pose(skeleton: Skeleton3D, pose: Animation, bone_name: String) -> bool:
	var bone := skeleton.find_bone(bone_name)
	var path := NodePath("CoolGuy/Skeleton3D:" + bone_name)
	var position := pose.find_track(path, Animation.TYPE_POSITION_3D)
	var rotation := pose.find_track(path, Animation.TYPE_ROTATION_3D)
	return (skeleton.get_bone_pose_position(bone).distance_to(pose.track_get_key_value(position, 0)) < 0.001
		and skeleton.get_bone_pose_rotation(bone).angle_to(pose.track_get_key_value(rotation, 0)) < 0.002)


func _check_body_grip(skeleton: Skeleton3D, model: Node3D, motion: String) -> void:
	var support := model.get_node(^"LeftHandGrip") as Marker3D
	var errors: Array[float] = []
	skeleton.skeleton_updated.connect(func() -> void:
		var right := skeleton.get_bone_global_pose(skeleton.find_bone(&"RightHand"))
		var left := skeleton.get_bone_global_pose(skeleton.find_bone(&"LeftHand"))
		var target := skeleton.global_transform * right * model.transform * support.position
		errors.append(target.distance_to(skeleton.to_global(left.origin)))
	, CONNECT_ONE_SHOT)
	await _frames(2)
	_check(errors.size() == 1 and errors[0] < 0.015,
		"The body support hand reaches its MP5 grip %s (%s m)" % [motion, errors])


func _body_photo(room: Node3D, player: Node3D, camera: Camera3D, model: Node3D) -> void:
	var review := Camera3D.new()
	review.fov = 43.0
	review.cull_mask &= ~PlayerViewLayers.FIRST_PERSON
	room.add_child(review)
	review.look_at_from_position(model.to_global(Vector3(-1.24, 0.38, -1.04)),
		player.global_position + Vector3(0, 1.13, -0.18))
	review.make_current()
	await _frames(5)
	await _photo("body-pose")
	camera.make_current()
	review.queue_free()


func _studio() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var model := MP5.instantiate() as SMGModel
	stage.add_child(model)
	var camera := Camera3D.new()
	var env := preload("res://lighting/studio_environment.tres").duplicate() as Environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#424950")
	camera.environment = env
	camera.fov = 43
	camera.near = 0.02
	stage.add_child(camera)
	camera.make_current()
	for offset: Vector3 in [Vector3(-1, 2, -1), Vector3(0.6, 1.1, 0.8), Vector3(-0.5, 0.1, 1.0)]:
		var lamp := DirectionalLight3D.new()
		stage.add_child(lamp)
		lamp.light_energy = 0.85
		lamp.look_at_from_position(offset, Vector3.ZERO)
	var center := Vector3(0, -0.013, -0.1168)
	camera.look_at_from_position(center + Vector3(-0.78, 0, 0), center)
	await _frames(5)
	await _photo("side")
	camera.look_at_from_position(center + Vector3(0, 0.78, 0), center, Vector3.RIGHT)
	await _frames(5)
	await _photo("top")
	camera.look_at_from_position(center + Vector3(-0.66, 0.31, -0.26), center)
	await _frames(5)
	await _photo("angle")
	model.set_modules(STUDIO_LOADOUT)
	camera.look_at_from_position(center + Vector3(-0.79, 0.32, -0.31), center + Vector3(0, 0, -0.06))
	await _frames(5)
	await _photo("modules-studio")
	model.set_modules(STUDIO_LOADOUT | HK416Model.Module.FLASHLIGHT)
	camera.look_at_from_position(center + Vector3(0.79, 0.32, -0.31), center + Vector3(0, 0, -0.06))
	await _frames(5)
	await _photo("side-flashlight-studio")
	model.set_modules(0)
	camera.look_at_from_position(center + Vector3(-0.66, 0.31, -0.26), center)
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color("#8d8d8d")
	clay.roughness = 0.75
	for mesh: MeshInstance3D in model.get_node(^"Model").find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = clay
	model.get_node(^"Model/ReceiverMarkings").hide()
	await _frames(5)
	await _photo("geometry")
	stage.queue_free()
