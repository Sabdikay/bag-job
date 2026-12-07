extends SceneTree
## Run with --headless --fixed-fps 60. Add -- --capture in Forward+ for player-camera views.

const PLAYER := preload("res://scenes/player/test_player.tscn")
const ReloadHandoff := preload("res://scripts/presentation/reload_handoff.gd")
const PlayerSettings := preload("res://scripts/game_settings.gd")

var _player: CharacterBody3D
var _failures := 0
var _capture := false


func _initialize() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	if _capture:
		world.add_child(preload("res://lighting/game_lighting.tscn").instantiate())
	_player = PLAYER.instantiate()
	world.add_child(_player)
	_player.set_physics_process(false)
	for avatar: int in [0, 1, 2, PlayerSettings.Avatar.COLE]:
		_player._request_avatar(avatar)
		_player._restart_input_blocked = false
		await _frames(3)
		for kind: int in _player.WEAPON_VIEWS:
			if avatar < PlayerSettings.Avatar.DEX and kind in [PistolWeapon.Kind.AR15, PistolWeapon.Kind.REVOLVER]:
				continue
			var weapon: PistolWeapon = _player.WEAPON_VIEWS[kind].instantiate()
			_player.equip_pistol(weapon)
			await _frames(48)
			await _check_weapon(weapon, avatar)
		_player.restart_for_round(Transform3D.IDENTITY)
		await _frames(3)
	world.queue_free()
	await process_frame
	print("Weapon handoff smoke: %d failures" % _failures)
	quit(1 if _failures > 0 else 0)


func _check_weapon(weapon: PistolWeapon, avatar: int) -> void:
	var hands: PistolHands = _player._pistol_hands
	var rig := hands._skeleton
	var name := "%s, %s" % [_player._body_model.name, weapon.display_name]
	var fitted_avatar := avatar in [PlayerSettings.Avatar.DEX, PlayerSettings.Avatar.COLE]
	var revolver := weapon as RevolverWeapon
	if weapon.kind in [PistolWeapon.Kind.PISTOL, PistolWeapon.Kind.HK416]:
		_check_cuff_skinning(hands, name)
	if avatar == PlayerSettings.Avatar.DEX and weapon.kind == PistolWeapon.Kind.PISTOL:
		_check_dex_arm_materials(hands)
	var gaps: Array[Vector2] = []
	var sleeve_ends_hidden := [true]
	var arm_bends: Array[Vector2] = [Vector2.ZERO]
	var measure := func() -> void:
		var left := rig.to_global(rig.get_bone_global_pose(rig.find_bone(&"LeftHand")).origin)
		var right := rig.to_global(rig.get_bone_global_pose(rig.find_bone(&"RightHand")).origin)
		gaps.append(Vector2(left.distance_to(hands._left_ik.target.origin), right.distance_to(hands._right_ik.target.origin)))
		if fitted_avatar:
			arm_bends[0] = arm_bends[0].max(_arm_bends(rig))
			sleeve_ends_hidden[0] = sleeve_ends_hidden[0] and _sleeve_ends_outside_camera(hands)
	rig.skeleton_updated.connect(measure)
	await _frames(3)
	_check(not gaps.is_empty() and gaps.back().length() < 0.025, name + " reaches both ready grips")
	var body_rig: Skeleton3D = _player._skeleton
	var sidearm: SidearmAction = _player._body_pistol_aim.sidearm
	var long_gun: Node3D = _player._body_ar15_aim.support_grip_model
	var body_grip: Transform3D
	var body_weapon: Node3D
	if revolver != null:
		var model := _player._body_revolver.get_child(0) as CartoonRevolver
		body_weapon = model
		body_grip = model.support_wrist_in_model()
	elif sidearm != null:
		body_weapon = sidearm
		body_grip = sidearm.grip_in_action(false)
	elif is_instance_valid(_player._body_glock) and _player._body_glock.visible:
		body_weapon = _player._body_glock
		var glock_action := body_weapon.get_node(^"CartoonPistol") as CartoonPistol
		body_grip = (glock_action.get_node(^"LeftHandGrip") as Node3D).transform
	else:
		body_weapon = long_gun if long_gun != null else _player._body_ar15_model
		body_grip = (body_weapon.get_node(^"LeftHandGrip") as Node3D).transform
	var body_gap: Array[float] = []
	body_rig.skeleton_updated.connect(func() -> void:
		var left := body_rig.get_bone_global_pose(body_rig.find_bone(&"LeftHand")).origin
		var right := body_rig.get_bone_global_pose(body_rig.find_bone(&"RightHand"))
		body_gap.append(left.distance_to(right * body_weapon.transform * body_grip.origin))
	, CONNECT_ONE_SHOT)
	await _frames(2)
	_check(not body_gap.is_empty() and body_gap[0] < 0.025,
		"%s shows the body support wrist on the grip (%s m)" % [name, body_gap])
	await _photo(avatar, weapon, "ready")
	_player.set_process(false)
	var mount: PistolAim = _player.pistol_mount
	mount.update_pose(0.85, true)
	hands.follow(weapon)
	await _frames(2)
	_check(not gaps.is_empty() and gaps.back().length() < 0.025, name + " reaches both aimed grips")
	await _photo(avatar, weapon, "aim")
	if fitted_avatar and weapon.kind == PistolWeapon.Kind.HK416:
		await _check_fitted_hk416_grips(weapon, hands, gaps, name)
	mount.reset_aim()
	_player.set_process(true)
	if revolver != null:
		revolver.revolver.live_mask = CartoonRevolver.FULL_CYLINDER & ~1
	elif weapon.pistol != null:
		weapon.pistol.ammo = 0
	else:
		weapon.ammo = weapon.get_magazine_capacity() - 1
	weapon.reload()
	var discarded := false
	var body_discarded := false
	var reached_belt := false
	var peak_error := 0.0
	var saw_reload_grip := false
	for frame: int in (180 if revolver != null else 115):
		await process_frame
		var copy := weapon.find_child("DiscardedMagazine", true, false) as Node3D
		var belt := ReloadHandoff.pocket(_player._skeleton)
		if copy != null and copy.visible and not discarded:
			discarded = true
			await _photo(avatar, weapon, "drop")
		var body_copy := body_weapon.find_child("DiscardedMagazine", true, false) as Node3D
		body_discarded = body_discarded or (body_copy != null and body_copy.visible)
		if fitted_avatar and not gaps.is_empty():
			peak_error = maxf(peak_error, gaps.back().length())
		if weapon.get_reload_hand_weight() > 0.85 and not gaps.is_empty():
			saw_reload_grip = true
			peak_error = maxf(peak_error, gaps.back().length())
			if not reached_belt and hands._left_ik.target.origin.distance_to(belt) < 0.055:
				reached_belt = true
				await _photo(avatar, weapon, "belt")
	rig.skeleton_updated.disconnect(measure)
	var tolerance := 0.022 if fitted_avatar else 0.07
	_check(saw_reload_grip and peak_error < tolerance, "%s keeps reload wrist contact (%.3f m)" % [name, peak_error])
	if fitted_avatar:
		_check(sleeve_ends_hidden[0], name + " keeps both sleeve ends out of the ready, aim, and reload views")
		_check(arm_bends[0].x < 84.0 and arm_bends[0].y < 149.0,
			"%s keeps a natural wrist and elbow bend (%.0f° / %.0f°)" % [name, arm_bends[0].x, arm_bends[0].y])
	if revolver == null and weapon.kind != PistolWeapon.Kind.REMINGTON_870:
		_check(discarded and body_discarded and reached_belt,
			name + " shows the dropped magazine in both views and reaches for its replacement")
	var ammo := weapon.capture_travel_state().ammo
	var full := CartoonRevolver.CAPACITY
	if revolver == null:
		full = weapon.pistol.magazine_size if weapon.pistol != null else int(weapon.call("get_magazine_capacity"))
	_check(ammo == full and weapon.get_reload_hand_weight() == 0.0, name + " finishes with both hands available")

	_player._start_taunt(3, SmokingVisual.HAND)
	await _frames(35)
	if not PistolWeapon.uses_long_gun_pose(weapon.kind):
		_check(hands._left_ik.target.origin.distance_to(weapon.get_left_hand_target().origin) > 0.06
			and hands._right_ik.target.is_equal_approx(weapon.get_right_hand_target()), name + " smokes with the support hand")
		await _photo(avatar, weapon, "smoking")
	else:
		_check(_player._smoke_state == SmokingVisual.MOUTH and not _player._smoking_visual.is_using_hand()
			and hands._left_ik.target.origin.distance_to(weapon.get_left_hand_target().origin) < 0.01,
			name + " keeps both hands on the weapon with the smoking prop in the mouth")
	_player._start_taunt(3, SmokingVisual.PINNED)
	await _frames(36)
	if avatar == 1:
		if weapon.kind == PistolWeapon.Kind.HK416:
			weapon.set_modules(weapon.get_module_mask() | HK416Model.Module.FOREGRIP)
			await _frames(3)
		_player.server_toggle_robber_mask()
		await _frames(15)
		var mask_gap: Array[float] = []
		rig.skeleton_updated.connect(func() -> void:
			var wrist := rig.get_bone_global_pose(rig.find_bone(&"LeftHand")).origin
			mask_gap.append(rig.to_global(wrist).distance_to(hands._left_ik.target.origin))
		, CONNECT_ONE_SHOT)
		await _frames(2)
		_check(hands._left_ik.target.origin.distance_to(weapon.get_left_hand_target().origin) > 0.06
			and hands._right_ik.target.is_equal_approx(weapon.get_right_hand_target())
			and not mask_gap.is_empty() and mask_gap[0] < 0.025,
			name + " reaches the balaclava while the smoke stays at the mouth")
		await _photo(avatar, weapon, "mask")
		await _frames(32)
	_check(hands._left_ik.target.origin.distance_to(weapon.get_left_hand_target().origin) < 0.01,
		name + " returns to the support grip")
	_player._start_taunt(3, SmokingVisual.OFF)


func _arm_bends(rig: Skeleton3D) -> Vector2:
	var maximum := Vector2.ZERO
	for side: String in ["Left", "Right"]:
		var hand := rig.find_bone(side + "Hand")
		var lower := rig.get_bone_parent(hand)
		var upper := rig.get_bone_parent(lower)
		var wrist := rig.get_bone_global_pose(hand)
		var elbow := rig.get_bone_global_pose(lower).origin
		var shoulder := rig.get_bone_global_pose(upper).origin
		var rest := rig.get_bone_rest(hand)
		var straight := wrist.basis * rest.basis.inverse() * rest.origin
		var forearm := wrist.origin - elbow
		maximum.x = maxf(maximum.x, rad_to_deg(straight.angle_to(forearm)))
		maximum.y = maxf(maximum.y, rad_to_deg((elbow - shoulder).angle_to(forearm)))
	return maximum


func _check_dex_arm_materials(hands: PistolHands) -> void:
	for sleeve: MeshInstance3D in [hands._body_sweater, hands._sleeves]:
		for surface: int in sleeve.mesh.get_surface_count():
			var fabric := sleeve.get_active_material(surface) as BaseMaterial3D
			_check(fabric != null and fabric.roughness >= 0.90 and fabric.metallic_specular <= 0.13
					and fabric.albedo_texture != null,
				"%s retains textured matte cloth on surface %d" % [sleeve.name, surface])
	for part: MeshInstance3D in [hands._body_hands, hands._skeleton.get_node(^"CH_Hands")]:
		var skin_material := part.get_active_material(0) as BaseMaterial3D
		_check(skin_material != null and skin_material.roughness >= 0.67 and skin_material.metallic_specular <= 0.23,
			"Dex's hands use the lower-gloss skin material")


func _sleeve_ends_outside_camera(hands: PistolHands) -> bool:
	var rig := hands._skeleton
	var camera := hands.get_parent() as Camera3D
	for side: String in ["Left", "Right"]:
		var upper := rig.find_bone(side + "UpperArm")
		var wrist := rig.find_bone(side + "Hand")
		var shoulder_rest := rig.get_bone_global_rest(upper)
		var axis := shoulder_rest.origin.direction_to(rig.get_bone_global_rest(wrist).origin)
		var cap := shoulder_rest.origin - axis * 0.052
		var up := Vector3.UP.slide(axis).normalized()
		var across := axis.cross(up)
		var skin_transform := rig.get_bone_global_pose(upper) * shoulder_rest.affine_inverse()
		for i: int in 8:
			var angle := TAU * i / 8.0
			var edge := cap + (up * cos(angle) + across * sin(angle)) * 0.035
			if camera.is_position_in_frustum(rig.to_global(skin_transform * edge)):
				return false
	return true


func _check_fitted_hk416_grips(weapon: PistolWeapon, hands: PistolHands, gaps: Array[Vector2], name: String) -> void:
	var modules := weapon.get_module_mask()
	var rig := hands._skeleton
	for grip: int in [HK416Model.Module.FOREGRIP, HK416Model.Module.ANGLED_GRIP, HK416Model.Module.HAND_STOP]:
		weapon.set_modules((modules & ~HK416Model.GRIPS) | grip)
		hands.follow(weapon)
		await _frames(2)
		_check(hands._hk_arm_pose.active and not gaps.is_empty() and gaps.back().length() < 0.025,
			"%s reaches both grips with module %d in the authored arm pose" % [name, grip])
		var error: Array[float] = []
		rig.skeleton_updated.connect(func() -> void:
			var wrist := rig.find_bone(&"RightHand")
			var elbow := rig.get_bone_parent(wrist)
			var posed_length := rig.get_bone_global_pose(wrist).origin.distance_to(rig.get_bone_global_pose(elbow).origin)
			error.append(absf(posed_length - rig.get_bone_rest(wrist).origin.length()))
		, CONNECT_ONE_SHOT)
		await _frames(2)
		_check(not error.is_empty() and error[0] < 0.002, name + " preserves the forearm length")
	weapon.set_modules(modules)
	hands.follow(weapon)


func _check_cuff_skinning(hands: PistolHands, name: String) -> void:
	var sleeves := hands._sleeves
	var cuff := sleeves.mesh.surface_get_arrays(1)
	var indices: PackedInt32Array = cuff[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = cuff[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = cuff[Mesh.ARRAY_WEIGHTS]
	var forearms: Array[StringName] = [&"LeftLowerArm", &"RightLowerArm"]
	var wrist_weight := 0.0
	for vertex in indices:
		for slot in range(vertex * 4, vertex * 4 + 4):
			if sleeves.skin.get_bind_name(bones[slot]) not in forearms:
				wrist_weight = maxf(wrist_weight, weights[slot])
	_check(not indices.is_empty() and is_zero_approx(wrist_weight),
		name + " keeps the visible cuffs on the forearms when the wrists turn")


func _photo(avatar: int, weapon: PistolWeapon, phase: String) -> void:
	if _capture:
		await RenderingServer.frame_post_draw
		var path := "/tmp/bag-handoff-%d-%s-%s.png" % [avatar, PistolWeapon.Kind.keys()[weapon.kind], phase]
		root.get_texture().get_image().save_png(path)


func _frames(count: int) -> void:
	for frame: int in count:
		await process_frame


func _check(passed: bool, message: String) -> void:
	if passed:
		print("PASS ", message)
	else:
		_failures += 1
		push_error(message)
