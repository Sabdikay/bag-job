extends SceneTree
## Run at --fixed-fps 60. Add -- --capture in Forward+ to save review views.

const RACK := ^"Props/SMGWeaponWall"
const PICKUP := ^"UpperLeft/PickupAnchor/VectorPickup"
const REPORT := "res://reports/vector/"

class Target extends Node3D:
	var hp := 100.0

	func apply_weapon_damage(amount: float, _zone: String) -> void:
		hp -= amount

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


func _physics_frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _photo(name: String) -> void:
	if not _capture:
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame.save_png(REPORT + name + ".png") == OK, "Capture " + name)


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
	var weapon := pickup.weapon as VectorWeapon
	var player := room.get_node(^"TestPlayer") as CharacterBody3D
	var camera := player.get_node(^"Camera3D") as Camera3D
	var mount := camera.get_node(^"PistolMount") as PistolAim
	var rest := pickup.global_transform
	player.set_physics_process(false)
	player.set_process(false)
	player.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_check(rack.find_children("PickupAnchor", "Marker3D", true, false).size() == 4
		and room._weapon_stands.has(pickup), "Four reusable bays and one registered Vector pickup")
	_check(PistolWeapon.is_smg(weapon.kind) and weapon.profile.caliber == ".45 ACP" and weapon.rounds_per_minute == 1100
		and weapon.get_magazine_capacity() == 25 and weapon.shot_range == 48.0,
		"The Vector uses its SMG gameplay profile")
	_check(weapon.profile.armor_penetration < preload("res://assets/weapons/profiles/ar15.tres").armor_penetration,
		"The Vector has lower in-game armor penetration than a rifle")
	for name in [&"Receiver", &"Barrel", &"Stock", &"Sights", &"MagazinePivot", &"Grip", &"Bolt", &"Trigger"]:
		_check(weapon.get_node_or_null("Recoil/Vector/Model/" + String(name)) is MeshInstance3D,
			"Independent exterior part " + String(name))
	var barrel := weapon.get_node(^"Recoil/Vector/Model/Barrel") as MeshInstance3D
	var muzzle := weapon.get_view_muzzle()
	var barrel_end := barrel.to_global(Vector3(0, 0, barrel.get_aabb().position.z))
	_check(absf(muzzle.to_local(barrel_end).z) < 0.0005, "Muzzle origin stays at the front of the barrel")
	if _capture:
		player.global_position = Vector3(rack.global_position.x + 0.59, 0, rack.global_position.z + 2.6)
		camera.look_at(rack.global_position)
		await _frames(4)
		await _photo("smg-rack")
	player.global_position = Vector3(rest.origin.x, 0, rest.origin.z + 1.35)
	camera.look_at(pickup.global_position)
	await _physics_frames(2)
	player._request_interaction()
	_check(pickup.taken and weapon.get_parent() == mount and weapon.is_active(), "E takes the Vector off the wall")
	if not weapon.is_active():
		quit(1)
		return
	await _frames(3)
	_check(player._body_vector_model.is_visible_in_tree()
		and (player._pistol_hands as PistolHands).visible, "The body model and first-person hands follow the owner")
	player.global_position = Vector3(1.2, 0, 6)
	player.rotation = Vector3.ZERO
	player._look_pitch = 0.0
	mount.reset_aim()
	room.get_node(^"HUD").hide()
	var hands := player._pistol_hands as PistolHands
	var animation_player := player._character_animation_player as AnimationPlayer
	var skeleton := player._skeleton as Skeleton3D
	player.set_process(true)
	player.locomotion_animation = &"Idle_loop"
	await _frames(3)
	var stance := animation_player.get_animation(&"vector/Idle")
	_check(animation_player.current_animation == &"vector/Idle"
		and _matches_pose(skeleton, stance, "RightLowerArm")
		and _matches_pose(skeleton, stance, "RightRingDistal"), "The Vector selects its Blender standing pose")
	await _check_body_grip(skeleton, player._body_vector_model as Node3D, camera, "standing")
	if _capture:
		await _body_photo(room, player, camera)
	player.locomotion_animation = &"Walk_loop"
	await _frames(2)
	var foot := skeleton.find_bone("RightFoot")
	var start_step := skeleton.get_bone_pose_rotation(foot)
	await _frames(15)
	_check(animation_player.current_animation == &"vector/Walk"
		and start_step.angle_to(skeleton.get_bone_pose_rotation(foot)) > 0.02
		and _matches_pose(skeleton, stance, "RightLowerArm")
		and _matches_pose(skeleton, stance, "RightRingDistal"), "Walking animates the legs and keeps the Vector grip")
	await _check_body_grip(skeleton, player._body_vector_model as Node3D, camera, "walking")
	player.locomotion_animation = &"Idle_loop"
	await _frames(2)
	player.set_process(false)
	for index in 16:
		mount.update_pose(1.0 / 60, false)
		hands.follow(weapon)
		await process_frame
	_check(_matches_pose(hands._skeleton, stance, "RightRingDistal")
		and _matches_pose(hands._skeleton, stance, "LeftIndexProximal"), "First-person fingers use the Blender grip")
	await _photo("vector-hip")
	var wrist_samples: Array[Vector2] = []
	var sample_wrist := _sample_right_wrist.bind(hands._skeleton, weapon.right_hand_grip, wrist_samples)
	hands._skeleton.skeleton_updated.connect(sample_wrist)
	for index in 45:
		mount.update_pose(1.0 / 60, true)
		hands.follow(weapon)
		await process_frame
	hands._skeleton.skeleton_updated.disconnect(sample_wrist)
	var max_wrist := Vector2.ZERO
	for sample in wrist_samples:
		max_wrist = max_wrist.max(sample)
	_check(wrist_samples.size() >= 30 and max_wrist.x < 50.0 and max_wrist.y < 0.015,
		"Right wrist stays on the grip without twisting into the cuff through ADS (%.1f deg, %.1f mm)"
		% [max_wrist.x, max_wrist.y * 1000.0])
	var sight := camera.to_local(weapon.iron_sight.global_position)
	var stock := camera.to_local(weapon.motion.to_global(weapon.motion.stock_rear_point))
	_check(Vector2(sight.x, sight.y).length() < 0.001 and stock.z < -camera.near - 0.03,
		"ADS centers the iron sights and leaves clearance at the stock")
	_check(hands._right_ik.target.origin.distance_to(weapon.right_hand_grip.global_position) < 0.002
		and hands._left_ik.target.origin.distance_to(weapon.left_hand_grip.global_position) < 0.002,
		"Both wrists use the authored Vector grip markers")
	await _photo("vector-ads")
	await _check_modules(player, weapon, hands, mount, camera)

	player.global_position.y = 30.0
	var forward := -camera.global_basis.z
	var target := _target(room, camera.global_position + forward * 3.0)
	weapon.shot_audio.stream = null
	await _physics_frames(2)
	var timestamps: Array[int] = []
	weapon.shot_fired.connect(func(_origin: Vector3) -> void: timestamps.append(Engine.get_physics_frames()))
	weapon.pull_trigger()
	await _physics_frames(24)
	weapon.release_trigger()
	_check(weapon.ammo == 24 and timestamps.size() == 1 and is_equal_approx(target.hp, 60.0),
		"Semi-auto fires once and deals 40 HP through the shared damage path")
	var magazine := weapon.get_node(^"Recoil/Vector/Model/MagazinePivot") as Node3D
	var seated := magazine.position
	weapon.reload()
	await _frames(21)
	_check(magazine.position.y < seated.y - 0.06 and weapon.get_reload_hand_weight() > .9 and weapon.ammo == 24,
		"Reload takes the magazine out before crediting ammo")
	await _frames(45)
	_check(weapon.ammo == 25 and magazine.position.is_equal_approx(seated), "Reload inserts the magazine and fills it")
	target.position += forward * 51.0
	await _physics_frames(2)
	timestamps.clear()
	_check(weapon.toggle_automatic(), "The fire selector engages automatic mode")
	weapon.pull_trigger()
	await _physics_frames(95)
	weapon.release_trigger()
	var ticks := timestamps[-1] - timestamps[0] if timestamps.size() > 1 else 0
	_check(weapon.ammo == 0 and timestamps.size() == 25 and ticks in range(77, 81),
		"The automatic burst matches 1100 RPM within one physics tick")
	_check(is_equal_approx(target.hp, 60.0), "A target beyond the game range takes no damage")

	player.global_position = Vector3(1.2, 0, 6)
	weapon.ammo = 11
	player.server_set_weapon_module(HK416Model.Module.SUPPRESSOR, true)
	await _physics_frames(2)
	player.server_drop_weapon()
	_check(not pickup.taken and pickup.global_position.distance_to(rest.origin) > 1.0
		and absf(pickup.global_position.y - 0.042) < 0.02 and player._pistol == null
		and pickup.display_modules == HK416Model.Module.SUPPRESSOR,
		"Dropping puts the same pickup on the floor and frees both hands")
	camera.look_at(pickup.global_position)
	await _physics_frames(2)
	player._request_interaction()
	_check(pickup.taken and player._pistol == weapon and weapon.ammo == 11 and weapon.automatic
		and weapon.get_module_mask() == HK416Model.Module.SUPPRESSOR,
		"E retrieves the dropped Vector with its ammunition, fire mode and suppressor")
	_check(room.restart_round(), "The round restarter accepts the SMG rack")
	await _frames(3)
	var fresh := room.get_node(RACK).get_node(PICKUP) as PistolPickup
	_check(not fresh.taken and fresh.global_transform.is_equal_approx(rest) and fresh.weapon.get_module_mask() == 0,
		"Restart returns the stock Vector to its original bay")
	room.queue_free()
	await process_frame
	if _capture:
		await _studio()
	print("Vector smoke: ", "PASS" if _failures == 0 else "FAIL")
	quit(0 if _failures == 0 else 1)


func _check_modules(player: CharacterBody3D, weapon: VectorWeapon, hands: PistolHands,
		mount: PistolAim, camera: Camera3D) -> void:
	var model := weapon.model
	var body := player._body_vector_model as VectorModel
	var optic_paths := {
		HK416Model.Module.HOLOGRAPHIC: ^"MountParts/HolographicSight",
		HK416Model.Module.REFLEX: ^"ReflexSight",
		HK416Model.Module.SCOPE_2X: ^"Scope2X",
	}
	var menu: WeaponModulesMenu
	if DisplayServer.get_name() == "headless":
		menu = preload("res://scenes/ui/weapon_modules.tscn").instantiate() as WeaponModulesMenu
		player.add_child(menu)
		menu.module_selected.connect(player._request_weapon_module)
		menu.open(weapon, camera, null)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var inspect := InputEventAction.new()
		inspect.action = &"weapon_modules"
		inspect.pressed = true
		player._unhandled_input(inspect)
		menu = player._module_menu as WeaponModulesMenu
	_check(is_instance_valid(menu) and menu.visible, "The Vector opens the weapon module menu")
	if is_instance_valid(menu):
		_check(menu._slots.size() == 3 and menu._slots_by_flag.size() == 6
			and not menu._slots_by_flag.has(HK416Model.Module.ACOG), "Menu offers exactly the requested six attachments")
		menu._choose_option(menu._slots_by_flag[HK416Model.Module.FOREGRIP], HK416Model.Module.FOREGRIP)
		menu._choose_option(menu._slots_by_flag[HK416Model.Module.SUPPRESSOR], HK416Model.Module.SUPPRESSOR)
		menu._choose_option(menu._slots_by_flag[HK416Model.Module.HOLOGRAPHIC], HK416Model.Module.HOLOGRAPHIC)
		if _capture:
			await _view_frames(35, weapon, hands, mount, false)
			await _photo("vector-modules")
		menu.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var equipped_mask := HK416Model.Module.FOREGRIP | HK416Model.Module.SUPPRESSOR | HK416Model.Module.HOLOGRAPHIC
	_check(model.module_mask == equipped_mask and body.module_mask == equipped_mask,
		"Menu applies the loadout to the first-person and body models")
	player.server_set_weapon_module(HK416Model.Module.ACOG, true)
	player.server_set_weapon_module(HK416Model.Module.MUZZLE_BRAKE, true)
	player.server_set_weapon_module(HK416Model.Module.ANGLED_GRIP, true)
	player.server_set_weapon_module(HK416Model.Module.HAND_STOP, true)
	_check(model.module_mask == equipped_mask, "The host rejects 4x, muzzle brake and other grips")
	var support := model.get_node(^"VerticalGripPose") as Marker3D
	_check(weapon.left_hand_grip.transform.is_equal_approx(support.transform)
		and is_equal_approx(weapon.motion.recoil_scale.y, 0.7), "The vertical grip moves the support wrist and affects game recoil")
	_check(weapon.shot_audio.bus == &"SuppressedShots" and weapon.get_shot_noise_scale() < 1.0
		and weapon.get_view_muzzle().global_position.is_equal_approx(model.get_node(^"Suppressor/Tip").global_position),
		"The suppressor uses the quiet bus and its visible muzzle")
	await _view_frames(35, weapon, hands, mount, false)
	var left := hands._skeleton.find_bone(&"LeftHand")
	var wrist_errors: Array[float] = []
	hands._skeleton.skeleton_updated.connect(func() -> void:
		var wrist := hands._skeleton.to_global(hands._skeleton.get_bone_global_pose(left).origin)
		wrist_errors.append(wrist.distance_to(weapon.left_hand_grip.global_position))
	, CONNECT_ONE_SHOT)
	await _view_frames(2, weapon, hands, mount, false)
	_check(not wrist_errors.is_empty() and wrist_errors[0] < 0.015, "The support hand reaches the mounted grip (%s)" % [wrist_errors])
	await _photo("vector-grip-hip")
	player.server_set_weapon_module(HK416Model.Module.FLASH_HIDER, true)
	_check(not model.get_node(^"Suppressor").visible and body.get_node(^"FlashHider").visible
		and weapon.shot_audio.bus == &"SFX"
		and weapon.get_view_muzzle().global_position.is_equal_approx(model.get_node(^"FlashHider/Tip").global_position),
		"The flash hider replaces the suppressor and moves the visible muzzle")
	for optic: int in optic_paths:
		player.server_set_weapon_module(optic, true)
		await _view_frames(40, weapon, hands, mount, true)
		var sight := camera.to_local(weapon.get_ads_sight().global_position)
		var stock := camera.to_local(weapon.motion.to_global(weapon.motion.stock_rear_point))
		_check(model.get_node(optic_paths[optic]).visible and body.get_node(optic_paths[optic]).visible
			and (model.module_mask & VectorModel.OPTICS) == optic and not model.get_node(^"Model/Sights").visible
			and Vector2(sight.x, sight.y).length() < 0.002 and stock.z < -camera.near - 0.03,
			"Optic %d is the only active sight and centers in ADS with stock clearance" % optic)
		await _photo("vector-optic-%d" % optic)
	_check(weapon.get_magnified_sight() == model.scope and is_equal_approx(model.scope.magnification, 2.0)
		and model.scope.is_processing(), "The 2x optic starts its magnified view")
	_check(weapon.capture_travel_state().module_mask == model.module_mask, "Travel state records the Vector loadout")
	player.server_set_weapon_module(HK416Model.Module.SCOPE_2X, false)
	player.server_set_weapon_module(HK416Model.Module.FLASH_HIDER, false)
	player.server_set_weapon_module(HK416Model.Module.FOREGRIP, false)
	await _view_frames(30, weapon, hands, mount, true)
	_check(model.module_mask == 0 and model.get_node(^"Model/Sights").visible
		and weapon.get_view_muzzle().position.is_equal_approx(model.stock_muzzle_position) and not model.scope.is_processing(),
		"Removing modules restores the stock Vector and shuts down the scope")


func _view_frames(count: int, weapon: VectorWeapon, hands: PistolHands, mount: PistolAim, aiming: bool) -> void:
	for frame in count:
		mount.update_pose(1.0 / 60.0, aiming)
		hands.follow(weapon, mount.get_pullback(), mount.get_inspection_weight())
		await process_frame


func _matches_pose(skeleton: Skeleton3D, pose: Animation, bone_name: String) -> bool:
	var bone := skeleton.find_bone(bone_name)
	var path := NodePath("CoolGuy/Skeleton3D:" + bone_name)
	var position := pose.find_track(path, Animation.TYPE_POSITION_3D)
	var rotation := pose.find_track(path, Animation.TYPE_ROTATION_3D)
	return (skeleton.get_bone_pose_position(bone).distance_to(pose.track_get_key_value(position, 0)) < 0.001
		and skeleton.get_bone_pose_rotation(bone).angle_to(pose.track_get_key_value(rotation, 0)) < 0.002)


func _sample_right_wrist(skeleton: Skeleton3D, grip: Marker3D, samples: Array[Vector2]) -> void:
	var wrist := skeleton.find_bone(&"RightHand")
	var rest := skeleton.get_bone_rest(wrist).basis.get_rotation_quaternion()
	var bend := rad_to_deg(rest.angle_to(skeleton.get_bone_pose_rotation(wrist)))
	var wrist_position := skeleton.to_global(skeleton.get_bone_global_pose(wrist).origin)
	samples.append(Vector2(bend, wrist_position.distance_to(grip.global_position)))


func _check_body_grip(skeleton: Skeleton3D, model: Node3D, camera: Camera3D, state: String) -> void:
	var support := model.get_node(^"LeftHandGrip") as Marker3D
	var grip_checks: Array[bool] = []
	skeleton.skeleton_updated.connect(func() -> void:
		var right := skeleton.get_bone_global_pose(skeleton.find_bone(&"RightHand"))
		var left := skeleton.get_bone_global_pose(skeleton.find_bone(&"LeftHand"))
		var weapon := skeleton.global_transform * right * model.transform
		var error := (weapon * support.position).distance_to(skeleton.to_global(left.origin))
		grip_checks.append(error < 0.012 and weapon.basis.z.dot(camera.global_basis.z) > 0.95)
	, CONNECT_ONE_SHOT)
	await _frames(2)
	_check(not grip_checks.is_empty() and grip_checks[0], "The body holds the Vector forward with both hands while %s" % state)


func _body_photo(room: Node3D, player: Node3D, camera: Camera3D) -> void:
	var review := Camera3D.new()
	review.fov = 45.0
	review.cull_mask &= ~PlayerViewLayers.FIRST_PERSON
	room.add_child(review)
	review.look_at_from_position(player.global_position + Vector3(1.6, 1.45, -2.1),
		player.global_position + Vector3(0, 0.92, -0.10))
	review.make_current()
	await _frames(5)
	await _photo("vector-body-pose")
	camera.make_current()
	review.queue_free()


func _target(room: Node, at: Vector3) -> Target:
	var target := Target.new()
	var area := DamageHitbox.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 0.8, 0.12)
	shape.shape = box
	area.add_child(shape)
	target.add_child(area)
	room.add_child(target)
	target.global_position = at
	return target


func _studio() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	stage.add_child(preload("res://assets/weapons/kriss_vector/vector_model.tscn").instantiate())
	var camera := Camera3D.new()
	var env := preload("res://lighting/studio_environment.tres").duplicate() as Environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#a3abb3")
	camera.environment = env
	camera.fov = 47
	camera.near = 0.02
	stage.add_child(camera)
	camera.make_current()
	for offset: Vector3 in [Vector3(-1, 2, -1), Vector3(0.6, 1.1, 0.8)]:
		var lamp := DirectionalLight3D.new()
		stage.add_child(lamp)
		lamp.light_energy = 1.15
		lamp.look_at_from_position(offset, Vector3.ZERO)
	var center := Vector3(0, 0.05, -0.031)
	camera.look_at_from_position(center + Vector3(-0.66, 0.17, -0.12), center)
	await _frames(5)
	await _photo("vector-studio")
	center = Vector3(0, 0.079, -0.281)
	camera.look_at_from_position(center + Vector3(-0.224, -0.038, 0.081), center)
	await _frames(5)
	await _photo("vector-front")
	stage.queue_free()
