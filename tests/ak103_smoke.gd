extends SceneTree
## Run at --fixed-fps 60. Use the normal renderer and -- --capture for screenshots.

const PICKUP := ^"Props/WeaponWall/AK103Pickup"
const REPORT := "res://reports/ak103/"
const STEP := 1.0 / 60.0
const BODY_GRIP := preload("res://assets/weapons/ak103/body_grip.gd")
const AUTHORED_RIGHT_FINGERS: Dictionary[StringName, Vector3] = {
	&"RightThumbProximal": Vector3(-0.00733168, 0.05263482, 0.09731257),
	&"RightIndexDistal": Vector3(0.00678515, 0.06454340, -0.00642358),
}

var _failures := 0
var _capture := false
var _player: CharacterBody3D
var _weapon: AK103Weapon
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
	_weapon = pickup.weapon as AK103Weapon
	var model := _weapon.model as AK103Model
	_check(room._weapon_stands.has(pickup), "Safehouse registers AK-103 for interaction and reset")
	var receiver := model.get_node(^"Model/Receiver") as MeshInstance3D
	var stock := model.get_node(^"Model/Stock") as MeshInstance3D
	_check(receiver.get_aabb().size.x > 0.05 and stock.get_aabb().size.z > 0.24,
		"Receiver has full thickness and stock has its own mesh")
	var supported_modules := HK416Model.OPTICS | HK416Model.MUZZLES | HK416Model.Module.EXTENDED_MAGAZINE
	_check(_weapon.get_module_mask() == 0 and _weapon.get_available_modules() == supported_modules,
		"AK-103 starts stock and supports optics, muzzle devices and the extended magazine")
	if _capture:
		room.get_node(^"HUD").hide()
		camera.global_position = pickup.global_position + Vector3(0.37, -0.51, 2.32)
		camera.look_at(pickup.global_position + Vector3(0.37, -0.40, 0.0))
		await _photo("rack")
		camera.position = Vector3(0, 1.56, 0)

	var target := pickup.global_position
	_player.global_position = Vector3(target.x, 0, target.z + 1.36)
	camera.look_at(target)
	await physics_frame
	var ray := camera.get_node(^"InteractionRay") as RayCast3D
	ray.force_raycast_update()
	_check(ray.get_collider() == pickup, "The upper rifle bay has an independent interaction area")
	_player._request_interaction()
	_check(pickup.taken and _player._pistol == _weapon
		and _weapon.profile.weapon_id == &"ak103" and _weapon.profile.caliber == "7.62×39 mm",
		"E equips the AK-103 with its own profile")
	if not pickup.taken:
		quit(1)
		return

	_player.global_position = Vector3(2.2, 0, 6.0)
	_player.rotation = Vector3.ZERO
	camera.rotation = Vector3.ZERO
	var full := _weapon.get_magazine_capacity()
	_check(full == 30 and _weapon.ammo == full and model.view_pose.origin.y < -0.28, "Draw starts lowered with 30 rounds")
	_weapon.pull_trigger()
	await _pose(false, 5)
	_check(not _weapon.can_enter_ads() and _weapon.ammo == full, "Draw gates ADS and firing")
	await _pose(false, 24)
	_check(_weapon.can_enter_ads(), "Draw reaches the ready pose")
	await _check_body_stance()
	await _check_wrists(false, "hip")
	await _photo("hip")

	_mount.inspecting_weapon = true
	await _pose(false, 36)
	await _check_wrists(false, "inspection")
	await _photo("inspection")
	_mount.inspecting_weapon = false
	await _pose(false, 36)

	await _pose(true, 4)
	_check(_weapon.motion.ads_weight > 0.2 and _weapon.motion.ads_weight < 0.96, "ADS transitions over several frames")
	await _pose(true, 42)
	var rear := camera.to_local(_weapon.iron_sight.global_position)
	var front := camera.to_local((model.get_node(^"FrontSightPost") as Marker3D).global_position)
	var stock_rear := camera.to_local(_weapon.motion.to_global(_weapon.motion.stock_rear_point))
	_check(Vector2(rear.x, rear.y).length() < 0.002 and Vector2(front.x, front.y).length() < 0.002
		and front.z < rear.z and stock_rear.z < -camera.near - 0.02,
		"Rear notch and front post converge with clearance behind the stock")
	var post: Marker3D = model.get_node(^"FrontSightPost")
	var line_start := _weapon.iron_sight.position + Vector3(0.0, 0.0018, 0.04)
	var line_end := post.position + Vector3(0.0, 0.0018, 0.008)
	_check(_first_sight_surface(model, line_start, line_end) == &"", "The sight meshes leave an unobstructed view above the front post")
	line_start = _weapon.iron_sight.position + Vector3(0.0, -0.0016, 0.04)
	line_end = post.position + Vector3(0.0, -0.0016, -0.012)
	var visible_part := _first_sight_surface(model, line_start, line_end)
	_check(visible_part == &"FrontSight", "The front post itself is visible through the notch (%s)" % visible_part)
	await _check_wrists(true, "ADS")
	await _photo("ads")

	await _pose(false, 42)
	var rest := _weapon.motion.position
	for frame in 5:
		_mount.record_camera_turn(Vector2(0.09, -0.022))
		await _pose(false, 1)
	var deflection := rest.distance_to(_weapon.motion.position)
	await _pose(false, 48)
	_check(deflection > 0.003 and rest.distance_to(_weapon.motion.position) < deflection * 0.2,
		"Turn inertia deflects the rifle and settles")
	var bolt_home := model.bolt.position
	_weapon.pull_trigger()
	await _pose(false, 2)
	_weapon.release_trigger()
	_check(_weapon.ammo == full - 1 and model.bolt.position.z > bolt_home.z
		and _weapon.motion.get_recoil_translation().z > 0.004 and _weapon.shot_audio.playing,
		"Shot consumes ammo, cycles the bolt and kicks the view")
	await _pose(false, 12)
	_check(model.bolt.position.is_equal_approx(bolt_home), "Bolt returns to its rest position")
	_weapon.toggle_automatic()
	_weapon.pull_trigger()
	await _pose(false, 14)
	_weapon.release_trigger()
	var burst_ammo := _weapon.ammo
	await _pose(false, 9)
	_check(_weapon.rounds_per_minute == 600 and burst_ammo == full - 4 and _weapon.ammo == burst_ammo,
		"Automatic fire runs at 600 rounds per minute and stops on release")

	var magazine_home := model.magazine.transform
	_weapon.reload()
	await _pose(false, 16)
	_check(model.magazine.position.y < magazine_home.origin.y - 0.03 and model.magazine.visible
		and model.magazine.rotation.x < -0.08 and not _weapon.can_enter_ads(), "Magazine rocks away during extraction")
	await _check_wrists(false, "magazine extraction")
	await _photo("reload-out")
	await _pose(false, 7)
	_check(not model.magazine.visible and _weapon.ammo == burst_ammo, "Old magazine clears before ammo refills")
	await _pose(false, 11)
	_check(model.magazine.visible and model.magazine.position.x < magazine_home.origin.x - 0.02,
		"Replacement magazine comes in from the support side")
	await _check_wrists(false, "magazine insertion")
	await _photo("reload-in")
	await _pose(false, 29)
	_check(_weapon.ammo == full and model.magazine.transform.is_equal_approx(magazine_home),
		"Completed reload seats the magazine and refills")
	await _check_modules(camera, model)

	_weapon.restore_travel_state(PistolWeapon.TravelState.new(_weapon.kind, 19, true))
	_weapon.reload()
	await _pose(false, 25)
	var sidearm := room.get_node(^"Props/WeaponWall/PistolPickup") as PistolPickup
	_check(sidearm.interact(_player) and _player._pistol == _weapon, "Equip waits for animated stow")
	await _pose(false, 7)
	_check(not _weapon.can_enter_ads() and model.view_pose.origin.y < -0.03
		and model.magazine.visible, "Stow lowers the rifle and cancels an unfinished reload")
	await _photo("stow")
	await _pose(false, 13)
	_check(_player._pistol == sidearm.weapon and not _weapon.is_visible_in_tree(), "Stow completes the switch")
	_player.server_select_quick_slot(1)
	_check(_player._pistol == _weapon and _weapon.ammo == 19 and _weapon.automatic
		and _weapon.get_module_mask() == HK416Model.Module.SCOPE_2X,
		"Primary slot restores the AK-103's retained ammo, fire mode and optic")
	_check(room.restart_round(), "Round restart succeeds")
	await process_frame
	await process_frame
	var restored := room.get_node(PICKUP) as PistolPickup
	_check(not restored.taken and restored.weapon.is_visible_in_tree() and restored.weapon.get_module_mask() == 0,
		"Stock AK-103 returns to the rack after reset")
	room.queue_free()
	await process_frame
	if _capture:
		for frame in 4:
			await RenderingServer.frame_post_draw
	print("AK-103 smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_modules(camera: Camera3D, model: AK103Model) -> void:
	var menu := preload("res://scenes/ui/weapon_modules.tscn").instantiate() as WeaponModulesMenu
	root.add_child(menu)
	menu.open(_weapon, camera, null)
	var overlay := menu.get_node(^"Overlay")
	_check(overlay.has_node(^"Optic") and overlay.has_node(^"Muzzle") and overlay.has_node(^"Magazine")
		and not overlay.has_node(^"Side") and not overlay.has_node(^"Grip"), "Inspection offers the three supported slots")
	menu.close()
	menu.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_player.server_set_weapon_module(HK416Model.Module.FOREGRIP, true)
	_check(_weapon.get_module_mask() == 0, "Host rejects a grip request for the AK-103")
	var body := _player._body_ak103_model as AK103Model
	var rail := model.get_node(^"Model/OpticRail") as MeshInstance3D
	var lenses := {
		HK416Model.Module.HOLOGRAPHIC: ^"Lens", HK416Model.Module.REFLEX: ^"ReflexSight/Lens",
		HK416Model.Module.ACOG: ^"ACOG/Ocular", HK416Model.Module.SCOPE_2X: ^"Scope2X/Ocular",
	}
	var housings := {
		HK416Model.Module.HOLOGRAPHIC: ^"MountParts/HolographicSight", HK416Model.Module.REFLEX: ^"ReflexSight/Housing",
		HK416Model.Module.ACOG: ^"ACOG/Housing/Housing", HK416Model.Module.SCOPE_2X: ^"Scope2X/Housing/Housing",
	}
	for flag: int in lenses:
		_player.server_set_weapon_module(flag, true)
		await _pose(true, 40)
		var lens := model.get_node(lenses[flag]) as MeshInstance3D
		var housing := model.get_node(housings[flag]) as MeshInstance3D
		_check(_optic_seats_on_rail(model, rail, housing), "%s seats on both sides of the rail teeth" % housings[flag])
		var sight := camera.to_local(_weapon.get_ads_sight().global_position)
		_check(model.module_mask == flag and body.module_mask == flag and rail.visible and lens.is_visible_in_tree()
			and Vector2(sight.x, sight.y).length() < 0.002 and _weapon.iron_sight.global_position.distance_to(lens.global_position) < 0.001,
			"%s uses the upper rail and centers its lens in ADS" % lens.get_parent().name)
	await _pose(false, 40)

	var stock_mag := model.get_node(^"Model/MagazinePivot/Magazine") as MeshInstance3D
	var extended_mag := model.get_node(^"Model/MagazinePivot/ExtendedMagazine") as MeshInstance3D
	_player.server_set_weapon_module(HK416Model.Module.EXTENDED_MAGAZINE, true)
	_check(extended_mag.visible and not stock_mag.visible and extended_mag.get_aabb().size.y > stock_mag.get_aabb().size.y + 0.025
		and _weapon.get_magazine_capacity() == 40 and _weapon.ammo == 30, "Long curved magazine fits the same pivot and keeps loaded ammo")
	_weapon.reload()
	await _pose(false, 24)
	_check(not extended_mag.is_visible_in_tree(), "The extended magazine follows the animated reload pivot")
	await _pose(false, 40)
	_check(_weapon.ammo == 40 and extended_mag.is_visible_in_tree(), "Reload fills the extended magazine to 40")
	var saved := _weapon.capture_travel_state()
	var supported_mask := saved.module_mask
	saved.module_mask |= HK416Model.SIDE_MODULES
	_player.server_set_weapon_module(HK416Model.Module.EXTENDED_MAGAZINE, false)
	_check(_weapon.ammo == 30 and stock_mag.visible, "Switching to the stock magazine clamps loaded ammo")
	_weapon.restore_travel_state(saved)
	_check(extended_mag.visible and _weapon.ammo == 40 and _weapon.get_module_mask() == supported_mask,
		"Travel restore preserves supported modules and ammo while discarding old side attachments")
	_player.server_set_weapon_module(HK416Model.Module.EXTENDED_MAGAZINE, false)

	var muzzle := _weapon.get_view_muzzle()
	var stock_muzzle := muzzle.position
	_player.server_set_weapon_module(HK416Model.Module.SUPPRESSOR, true)
	_check(muzzle.position.z < stock_muzzle.z and _weapon.shot_audio.bus == &"SuppressedShots"
		and _weapon.get_shot_noise_scale() < 1.0, "Suppressor moves the muzzle to its tip and muffles the shot")
	_player.server_set_weapon_module(HK416Model.Module.SUPPRESSOR, false)
	_check(muzzle.position == stock_muzzle, "Removing the muzzle attachment restores the stock muzzle")
	_player.server_set_weapon_module(HK416Model.Module.LASER, true)
	_player.server_set_weapon_module(HK416Model.Module.FLASHLIGHT, true)
	_check(_weapon.get_module_mask() == HK416Model.Module.SCOPE_2X, "Host rejects laser and flashlight requests for the AK-103")


func _optic_seats_on_rail(model: AK103Model, rail: MeshInstance3D, housing: MeshInstance3D) -> bool:
	# Sample both outer shoulders of two teeth under the shortest clamp.
	for x: float in [-0.013, 0.013]:
		for z: float in [-0.02384, -0.04321]:
			var probe := Vector2(x, z)
			var rail_top := _seat_surface_height(model, rail, probe, true)
			var clamp_bottom := _seat_surface_height(model, housing, probe, false)
			var seat_depth := rail_top - clamp_bottom
			if not (seat_depth >= 0.0005 and seat_depth <= 0.003):
				print("Optic contact at %s: tooth %.6f, clamp %.6f" % [probe, rail_top, clamp_bottom])
				return false
	return true


func _seat_surface_height(model: AK103Model, part: MeshInstance3D, probe: Vector2, from_above: bool) -> float:
	const MM_PER_METER := 1000.0 # Keep tooth triangles above the intersection tolerance.
	var to_model := model.global_transform.affine_inverse() * part.global_transform
	var to_part := to_model.affine_inverse()
	var low := (to_part * Vector3(probe.x, 0.164, probe.y)) * MM_PER_METER
	var high := (to_part * Vector3(probe.x, 0.177, probe.y)) * MM_PER_METER
	var height := -INF if from_above else INF
	var faces := part.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(low, high,
			faces[i] * MM_PER_METER, faces[i + 1] * MM_PER_METER, faces[i + 2] * MM_PER_METER)
		if hit != null:
			var point: Vector3 = to_model * (hit / MM_PER_METER)
			height = maxf(height, point.y) if from_above else minf(height, point.y)
	return height


func _pose(ads: bool, frames: int) -> void:
	for frame in frames:
		_mount.update_pose(STEP, ads, false, _weapon.get_reload_hand_weight())
		var hands := _player._pistol_hands as PistolHands
		if _player._pistol == _weapon and hands != null:
			hands.follow(_weapon, _mount.get_pullback(), _mount.get_inspection_weight())
		await process_frame


func _check_wrists(ads: bool, label: String) -> void:
	var skeleton := (_player._pistol_hands as PistolHands)._skeleton
	var errors: Array[float] = []
	var finger_errors: Array[float] = []
	var inspection := _mount.get_inspection_weight() > 0.95
	var support_release: Array[float] = []
	skeleton.skeleton_updated.connect(func() -> void:
		var support := _weapon.left_hand_grip.global_position.lerp(
			_weapon.get_reload_hand_target().origin, _weapon.get_reload_hand_weight())
		var right := skeleton.get_bone_global_pose(skeleton.find_bone(&"RightHand"))
		var left := skeleton.get_bone_global_pose(skeleton.find_bone(&"LeftHand"))
		errors.append(skeleton.to_global(right.origin).distance_to(_weapon.right_hand_grip.global_position))
		var gap := skeleton.to_global(left.origin).distance_to(support)
		if inspection:
			support_release.append(gap)
		else:
			errors.append(gap)
		for name: StringName in AUTHORED_RIGHT_FINGERS:
			var bone := skeleton.get_bone_global_pose(skeleton.find_bone(name))
			var point := _weapon.model.to_local(skeleton.to_global(bone.origin))
			finger_errors.append(point.distance_to(AUTHORED_RIGHT_FINGERS[name]))
	, CONNECT_ONE_SHOT)
	await _pose(ads, 2)
	var wrist_count := 1 if inspection else 2
	_check(errors.size() == wrist_count and errors.max() < 0.024, "Wrists track %s (%s m)" % [label, errors])
	_check(finger_errors.size() == AUTHORED_RIGHT_FINGERS.size() and finger_errors.max() < 0.004,
		"Trigger hand matches the authored grip in %s (%s m)" % [label, finger_errors])
	if inspection:
		_check(support_release.size() == 1 and support_release[0] > 0.25, "Inspection moves the support hand clear")


func _check_body_stance() -> void:
	_player.locomotion_animation = &"Idle_loop"
	_player._look_pitch = 0.0
	_player.camera.rotation = Vector3.ZERO
	_mount.reset_aim()
	_player.set_process(true)
	# Manual view samples advance the gun's draw, but the actor's slot raise
	# only advances while the player processes.
	for frame: int in 20:
		await process_frame
	var skeleton := _player._skeleton as Skeleton3D
	var body := _player._body_ak103_model as AK103Model
	var wrist_gaps: Array[float] = []
	var wrist_twist: Array[float] = []
	var angles: Array[float] = []
	skeleton.skeleton_updated.connect(func() -> void:
		var right := skeleton.get_bone_global_pose(skeleton.find_bone(&"RightHand"))
		var left := skeleton.get_bone_global_pose(skeleton.find_bone(&"LeftHand"))
		var weapon_pose := right * body.transform
		var right_grip := weapon_pose * BODY_GRIP.RIGHT_WRIST
		wrist_gaps.append(right.origin.distance_to(right_grip.origin))
		wrist_twist.append(right.basis.get_rotation_quaternion().angle_to(right_grip.basis.get_rotation_quaternion()))
		wrist_gaps.append(left.origin.distance_to((weapon_pose * body.get_support_pose()).origin))
		angles.append(-weapon_pose.basis.z.normalized().y)
	, CONNECT_ONE_SHOT)
	await process_frame
	await process_frame
	_player.set_process(false)
	_check(wrist_gaps.size() == 2 and wrist_gaps.max() < 0.004, "Standing body keeps both wrists on the grips (%s m)" % [wrist_gaps])
	_check(wrist_twist.size() == 1 and wrist_twist[0] < 0.01, "Right wrist matches the authored grip orientation")
	_check(angles.size() == 1 and angles[0] < -0.04 and angles[0] > -0.25,
		"Standing body carries the rifle with the muzzle lowered (%s)" % [angles])


func _first_sight_surface(model: AK103Model, start: Vector3, end: Vector3) -> StringName:
	var closest_part := &""
	var closest_distance := INF
	for part: MeshInstance3D in model.get_node(^"Model").find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree():
			continue
		var to_mesh := part.global_transform.affine_inverse() * model.global_transform
		var a := to_mesh * start
		var b := to_mesh * end
		var faces := part.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var hit: Variant = Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i + 1], faces[i + 2])
			if hit != null:
				var distance := a.distance_squared_to(hit)
				if distance < closest_distance:
					closest_distance = distance
					closest_part = part.name
	return closest_part


func _studio() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	stage.add_child(preload("res://assets/weapons/ak103/ak103_model.tscn").instantiate())
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#505861")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#dbdeeb")
	environment.ambient_light_energy = 1.0
	world.environment = environment
	stage.add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, 52, 0)
	key.light_energy = 1.65
	stage.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-26, -120, 0)
	rim.light_energy = 1.1
	stage.add_child(rim)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.66
	stage.add_child(camera)
	camera.position = Vector3(1.8, 0.04, -0.122)
	camera.look_at(Vector3(0, 0.04, -0.122))
	camera.make_current()
	await process_frame
	await _photo("profile")
	camera.position = Vector3(1.65, 0.72, 0.72)
	camera.look_at(Vector3(0, 0.045, -0.122))
	await process_frame
	await _photo("three-quarter")
	stage.queue_free()
	await process_frame


func _photo(name: String) -> void:
	if _capture:
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(REPORT + name + ".png") == OK, "Captured " + name)


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		_failures += 1
		push_error(label)
