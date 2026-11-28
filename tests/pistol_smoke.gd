extends SceneTree
## Run with: godot --headless --fixed-fps 60 --path . --script res://tests/pistol_smoke.gd

const TURN_TEST_RADIANS := 0.075

var _failures: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/greybox_test_room.tscn") as PackedScene
	_check(scene != null, "Greybox scene loads with pistol integration")
	if scene == null:
		_finish()
		return
	var room := scene.instantiate()
	root.add_child(room)
	current_scene = room
	await process_frame
	_check(room.has_node("Props/PistolStand"), "Pistol stand is present")
	_check(room.has_node("Props/PistolStand/Weapon/Recoil/CartoonPistol"), "Pistol scene is present")
	_check(room.has_node("Props/PistolStand/Weapon/ShotAudio"), "Pistol shot audio is present")
	_check(room.has_node("Props/PistolStand/Weapon/CockingAudio"), "Pistol cocking audio is present")
	_check(room.has_node("Props/PistolStand/Weapon/LoadingAudio"), "Pistol loading audio is present")
	_check(room.has_node("TestPlayer/Camera3D/PistolMount"), "Player pistol mount is present")
	for action: StringName in [&"shoot", &"aim", &"reload", &"toggle_fire_mode"]:
		_check(InputMap.has_action(action), "Pistol input action exists: %s" % action)
		_check(not InputMap.action_get_events(action).is_empty(), "Pistol input is bound: %s" % action)
	var right_click := InputEventMouseButton.new()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	_check(InputMap.event_is_action(right_click, &"aim"), "Right mouse button is bound to aim")
	await _check_aim(room)
	room.queue_free()
	await process_frame
	await _check_burst()
	_finish()


func _check_aim(room: Node) -> void:
	var player := room.get_node("TestPlayer") as CharacterBody3D
	var camera := player.get_node("Camera3D") as Camera3D
	var mount := camera.get_node("PistolMount") as PistolAim
	var pickup := room.get_node("Props/PistolStand") as PistolPickup
	var weapon := pickup.weapon
	var crosshair := room.get_node("HUD/Overlay/Crosshair") as Control
	await process_frame
	_check(crosshair.visible, "The interaction crosshair is visible before pickup")
	_check(pickup.interact(player) and weapon.get_parent() == mount, "Pistol pickup equips the aim mount")
	_check(not crosshair.visible, "The reticle is hidden while the pistol is drawn at the hip")
	_check_camera_follow(mount, camera, weapon.pistol.muzzle)
	_check_turn_sway(mount, camera, weapon.iron_sight)
	var base_fov := camera.fov
	var hip_position := mount.position
	var camera_forward := -camera.global_basis.z
	var rest_muzzle := weapon.pistol.get_aim_transform().origin
	var rest_grip := weapon.right_hand_grip.global_position
	var small_motion := Vector2(-0.06, 0.04)
	_check(mount.apply_look(small_motion, false).is_zero_approx(), "Small motions steer the pistol without turning the camera")
	mount.update_pose(1.0 / 60.0, false)
	var first_muzzle_travel := rest_muzzle.distance_to(weapon.pistol.get_aim_transform().origin)
	var first_grip_travel := rest_grip.distance_to(weapon.right_hand_grip.global_position)
	_check(mount.get_aim_offset().length() > 0.0 and mount.get_aim_offset().length() < small_motion.length(),
		"The barrel starts turning immediately and eases toward the target angle")
	_check(first_muzzle_travel > first_grip_travel * 2.0, "The muzzle leads the right-hand grip during a flick")
	mount.update_pose(0.5, false)
	_check(rest_grip.distance_to(weapon.right_hand_grip.global_position) > first_grip_travel * 3.0,
		"The grip catches up after mouse motion stops")
	var muzzle_forward := -weapon.pistol.get_aim_transform().basis.z.normalized()
	_check(muzzle_forward.angle_to(camera_forward) > 0.04, "The muzzle can point away from the center of the camera")
	mount.reset_aim()
	mount.apply_look(Vector2(-0.14, 0.06), false)
	mount.update_pose(1.0 / 60.0, false)
	mount.update_pose(1.0, false)
	muzzle_forward = -weapon.pistol.get_aim_transform().basis.z.normalized()
	var shots: Array[Transform3D] = []
	weapon.pistol.fired.connect(func(muzzle: Transform3D) -> void: shots.append(weapon.get_ballistic_transform(muzzle)))
	var slide := weapon.pistol.find_child("PistolSlide", true, false) as Node3D
	var slide_rest := weapon.pistol.to_local(slide.global_position)
	var base_camera := camera.basis
	# Keep the aim check independent of audio playback during test shutdown.
	weapon.shot_audio.stream = null
	weapon.pull_trigger()
	await create_timer(0.12).timeout
	var direction_error := (-shots[0].basis.z.normalized()).angle_to(muzzle_forward) if not shots.is_empty() else INF
	_check(shots.size() == 1 and direction_error < 0.001, "The shot follows the offset barrel (%d shots, %.5f rad error)" % [shots.size(), direction_error])
	_check(weapon.motion.position.z > 0.005, "The pistol shot kicks the spring back")
	_check(camera.basis.is_equal_approx(base_camera * weapon.motion.get_camera_recoil_basis())
		and (base_camera.inverse() * camera.basis).get_euler().x > deg_to_rad(0.15),
		"Camera recoil stays on top of the player's look pitch across physics ticks")
	var casing := room.get_node_or_null("PistolShellCasing") as RigidBody3D
	var animated_casing := weapon.pistol.find_child("ShellCasing", true, false) as MeshInstance3D
	_check(casing != null and casing.linear_velocity.dot(camera.global_basis.x) > 1.0
		and animated_casing != null and not animated_casing.visible,
		"Only the world-space pistol casing is visible and it clears the sights to the right")
	_check(weapon.pistol.to_local(slide.global_position).distance_to(slide_rest) > 0.01,
		"The authored slide cycles with the pistol shot")
	_check(mount.apply_look(small_motion, true).length() > 0.0, "Mouse motion turns the camera inside the aim limit while aiming")
	mount.update_pose(1.0 / 60.0, true)
	var transition_fov := camera.fov
	mount.update_pose(1.0, true)
	_check(camera.fov < transition_fov and transition_fov < base_fov, "Aiming transitions smoothly into a closer view")
	var sight_position := camera.to_local(weapon.iron_sight.global_position)
	_check(Vector2(sight_position.x, sight_position.y).length() < 0.001, "Aiming centers the pistol sights in the camera")
	mount.update_pose(1.0, false)
	_check(mount.position.is_equal_approx(hip_position) and is_equal_approx(camera.fov, base_fov), "Releasing aim restores the hip pose and FOV")
	_check(mount.apply_look(small_motion, false).is_zero_approx(), "Free aim resumes after release")
	await _check_grip(room, player, mount, weapon)


func _check_camera_follow(mount: PistolAim, camera: Camera3D, muzzle: Node3D) -> void:
	const FRAME_TIME := 1.0 / 60.0
	var pitch_range := Vector2(-PI, PI)
	var turns: Array[float] = []
	for angle: float in [0.6, 2.0, 9.0]:
		mount.reset_aim()
		mount.apply_look(Vector2(deg_to_rad(angle), 0.0), false)
		var turn := 0.0
		for frame in 4:
			turn += mount.follow_free_aim(FRAME_TIME, pitch_range).x
			mount.update_pose(FRAME_TIME, false)
		turns.append(turn)
	_check(is_zero_approx(turns[0]), "Small barrel adjustments leave the camera still")
	_check(turns[1] > 0.0 and turns[2] > turns[1], "The camera follows faster as the barrel moves farther off center")
	var total_yaw := turns[2]
	for frame in 60:
		total_yaw += mount.follow_free_aim(FRAME_TIME, pitch_range).x
		mount.update_pose(FRAME_TIME, false)
	_check(absf(total_yaw - deg_to_rad(7.75)) < 0.001 and mount.follow_free_aim(FRAME_TIME, pitch_range).is_zero_approx(),
		"The camera catches up and stops with only a small free-aim zone remaining")
	var screen := camera.get_viewport().get_visible_rect()
	for yaw_sign: float in [-1.0, 1.0]:
		mount.reset_aim()
		var flick := Vector2(deg_to_rad(120.0) * yaw_sign, 0.0)
		var immediate := mount.apply_look(flick, false)
		var camera_turn := 0.0
		var fastest_turn := 0.0
		var largest_turn_change := 0.0
		var fastest_barrel_turn := 0.0
		var fastest_barrel_return := 0.0
		var previous_turn := 0.0
		var distance_to_edge := screen.size.x
		var muzzle_start := camera.unproject_position(muzzle.global_position).x
		var barrel_led := false
		var edge_x := screen.position.x if yaw_sign > 0.0 else screen.end.x
		for frame in 90:
			var step := mount.follow_free_aim(FRAME_TIME, pitch_range).x
			camera_turn += step
			fastest_turn = maxf(fastest_turn, absf(step))
			largest_turn_change = maxf(largest_turn_change, absf(step - previous_turn))
			previous_turn = step
			var previous_yaw := mount.get_aim_offset().x
			mount.update_pose(FRAME_TIME, false)
			var barrel_yaw := mount.get_aim_offset().x
			fastest_barrel_turn = maxf(fastest_barrel_turn, absf(barrel_yaw - previous_yaw))
			fastest_barrel_return = maxf(fastest_barrel_return, absf(previous_yaw) - absf(barrel_yaw))
			var muzzle_x := camera.unproject_position(muzzle.global_position).x
			distance_to_edge = minf(distance_to_edge, absf(muzzle_x - edge_x))
			if is_zero_approx(camera_turn):
				barrel_led = barrel_led or absf(muzzle_x - muzzle_start) > 1.0
		var edge_fraction := distance_to_edge / screen.size.x
		_check(immediate.is_zero_approx() and barrel_led and edge_fraction > 0.035 and edge_fraction < 0.26,
			"The muzzle leads a wide flick with room at the edge (yaw sign %.0f, margin %.2f)" % [yaw_sign, edge_fraction])
		_check(fastest_barrel_turn < deg_to_rad(19.0) and fastest_turn <= deg_to_rad(10.01)
			and largest_turn_change < deg_to_rad(4.0),
			"Wide turns build speed across frames for the muzzle and camera (yaw sign %.0f)" % yaw_sign)
		_check(fastest_barrel_return < deg_to_rad(5.0), "The barrel eases back after a wide flick (yaw sign %.0f)" % yaw_sign)
		_check(fastest_turn > deg_to_rad(4.0) and absf(camera_turn - deg_to_rad(118.75) * yaw_sign) < 0.001,
			"The camera quickly picks up the rest of a wide flick (yaw sign %.0f)" % yaw_sign)
	mount.reset_aim()
	mount.apply_look(Vector2(0.12, -0.5), false)
	for frame in 3:
		mount.update_pose(FRAME_TIME, false)
	var follow := mount.follow_free_aim(FRAME_TIME, Vector2(0.0, PI))
	_check(follow.x > 0.0 and is_zero_approx(follow.y), "The camera can follow yaw even at its pitch limit")
	mount.reset_aim()


func _check_turn_sway(mount: PistolAim, camera: Camera3D, sight: Marker3D) -> void:
	for aiming: bool in [false, true]:
		var slow := _measure_turn(mount, camera, sight, aiming, 24)
		var fast := _measure_turn(mount, camera, sight, aiming, 2)
		var mode := "ADS" if aiming else "free aim"
		if aiming:
			_check(maxf(slow.y, fast.y) < 0.001, "Both slow and fast aimed turns keep the rear sight centered")
		else:
			_check(fast.x > slow.x * 1.15, "The same mouse travel turns the barrel farther at higher speed in free aim")
		var rest_yaw := 0.0 if aiming else TURN_TEST_RADIANS
		_check(absf(mount.get_aim_offset().x - rest_yaw) < 0.001,
			"The speed-dependent offset settles after the mouse stops in %s" % mode)
	mount.reset_aim()


func _measure_turn(mount: PistolAim, camera: Camera3D, sight: Marker3D, aiming: bool, turn_frames: int) -> Vector2:
	mount.reset_aim()
	mount.update_pose(1.0, aiming)
	var sight_x := camera.to_local(sight.global_position).x
	var look_step := Vector2(TURN_TEST_RADIANS / turn_frames, 0.0)
	var peak := Vector2.ZERO
	for frame in turn_frames + 48:
		if frame < turn_frames:
			mount.apply_look(look_step, aiming)
		mount.update_pose(1.0 / 60.0, aiming)
		var yaw := mount.get_aim_offset().x
		peak.x = maxf(peak.x, -yaw if aiming else yaw)
		peak.y = maxf(peak.y, absf(camera.to_local(sight.global_position).x - sight_x))
	return peak


func _check_grip(room: Node, player: CharacterBody3D, mount: PistolAim, weapon: PistolWeapon) -> void:
	var hands := mount.get_node_or_null("../PistolHands") as PistolHands
	_check(hands != null and hands.visible, "Drawing the pistol shows the first-person arms")
	if hands == null:
		return
	var skeleton := hands.get_node("Skeleton3D") as Skeleton3D
	var right_wrist := skeleton.find_bone(&"RightHand")
	var left_wrist := skeleton.find_bone(&"LeftHand")
	var wrist_errors: Array[Vector2] = []
	var capture_wrist_error := func() -> void:
		var right := skeleton.to_global(skeleton.get_bone_global_pose(right_wrist).origin)
		var left := skeleton.to_global(skeleton.get_bone_global_pose(left_wrist).origin)
		wrist_errors.append(Vector2(right.distance_to(weapon.right_hand_grip.global_position), left.distance_to(weapon.left_hand_grip.global_position)))
	skeleton.skeleton_updated.connect(capture_wrist_error, CONNECT_ONE_SHOT)
	await process_frame
	await process_frame
	_check(not wrist_errors.is_empty() and wrist_errors[0].x < 0.01 and wrist_errors[0].y < 0.01, "Both wrists follow the pistol in free aim")
	var safe := room.get_node("Props/Safe") as CarryableSafe
	var handle := safe.get_handle(&"RightHandle")
	player.global_position = handle.global_position - Vector3.UP
	_check(safe.request_handle(player, handle), "The armed player can take a safe handle")
	await process_frame
	await process_frame
	_check(not mount.visible and not hands.visible, "Carrying stows the pistol and releases the grip")
	_check(mount.get_aim_offset().is_zero_approx(), "Stowing clears the free-aim offset")
	safe.release_carrier(player)
	await process_frame
	await process_frame
	_check(mount.visible and hands.visible, "Releasing the safe restores the two-handed pistol grip")
	_check(mount.get_aim_offset().is_zero_approx(), "Redrawing starts from the neutral aim pose")


func _check_burst() -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	current_scene = arena
	var wall := StaticBody3D.new()
	wall.position = Vector3(0, 1.5, -6)
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 0.1)
	collision.shape = box
	wall.add_child(collision)
	var visual := MeshInstance3D.new()
	var surface := BoxMesh.new()
	surface.size = Vector3(3.8, 3.0, 0.04)
	visual.mesh = surface
	wall.add_child(visual)
	arena.add_child(wall)
	var player := (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
	arena.add_child(player)
	player.set_physics_process(false)
	var stand := (load("res://scenes/objects/pistol_stand.tscn") as PackedScene).instantiate() as PistolPickup
	stand.position.x = 3.0
	arena.add_child(stand)
	var weapon := stand.weapon
	weapon.shot_audio.stream = null
	weapon.cocking_audio.stream = null
	var burst_audio := weapon.get_node("BurstShotAudio") as AudioStreamPlayer3D
	_check(burst_audio.stream != null and burst_audio.stream.get_length() < CartoonPistol.BURST_SHOT_INTERVAL,
		"The short burst report finishes before the next round")
	burst_audio.stream = null
	await physics_frame
	stand.interact(player)
	await process_frame

	var toggle := InputEventAction.new()
	toggle.action = &"toggle_fire_mode"
	toggle.pressed = true
	player._unhandled_input(toggle)
	_check(player._interaction_message == "BURST" and weapon.pistol.burst_enabled, "The pistol selector displays BURST")
	var recoil_kicks: Array[float] = []
	var burst_ticks: Array[int] = []
	weapon.shot_fired.connect(func(_origin: Vector3) -> void:
		recoil_kicks.append(weapon.motion._recoil.position.velocity.z)
		burst_ticks.append(Engine.get_physics_frames())
	)
	weapon.pull_trigger()
	weapon.release_trigger()
	await physics_frame
	await physics_frame
	_check(weapon.pistol.ammo == 14 and burst_ticks.size() == 1, "The first burst round fires on the next physics tick")
	await create_timer(0.28).timeout
	var shot_gap := 0.12 * Engine.physics_ticks_per_second
	_check(weapon.pistol.ammo == 12 and burst_ticks.size() == 3 and recoil_kicks.min() > 0.0
		and absf(burst_ticks[1] - burst_ticks[0] - shot_gap) <= 1.0
		and absf(burst_ticks[2] - burst_ticks[1] - shot_gap) <= 1.0,
		"One tap fires three rounds with recoil, spaced about 120 ms apart")
	var marks: Array[Vector3] = []
	for mark: MeshInstance3D in weapon._impact_pool:
		if mark.visible:
			marks.append(mark.global_position)
	_check(marks.size() == 3 and marks[0].y + 0.10 < marks[1].y and marks[1].y + 0.10 < marks[2].y,
		"The three burst rounds make distinct wall marks that climb with recoil")
	_check(weapon._active_casings.size() == 3, "Three burst rounds eject three casings")
	_check(weapon._tracer_index == 0, "Burst rounds use impact marks and muzzle flashes without glowing tracers")

	var earliest_repeat := burst_ticks[0] + roundi(0.5 * Engine.physics_ticks_per_second) if not burst_ticks.is_empty() else 0
	while burst_ticks.size() == 3 and Engine.get_physics_frames() < earliest_repeat + 4:
		weapon.pull_trigger()
		weapon.release_trigger()
		await physics_frame
	_check(burst_ticks.size() == 4 and burst_ticks[3] >= earliest_repeat and burst_ticks[3] <= earliest_repeat + 2,
		"Repeated clicks cannot start the next burst before the 500 ms cycle")
	weapon.pull_trigger()
	await create_timer(1.0).timeout
	weapon.pull_trigger()
	await create_timer(0.25).timeout
	weapon.release_trigger()
	_check(weapon.pistol.ammo == 9 and recoil_kicks.size() == 6, "Holding the trigger still fires only one burst")
	var repeat_marks := weapon._impact_pool.slice(3, 6)
	_check(repeat_marks.size() == 3 and repeat_marks[0].visible and repeat_marks[1].visible and repeat_marks[2].visible
		and repeat_marks[0].global_position.y + 0.03 < repeat_marks[1].global_position.y
		and repeat_marks[1].global_position.y + 0.03 < repeat_marks[2].global_position.y,
		"The next burst leaves three distinct marks that climb with recoil")
	weapon.restore_travel_state(PistolWeapon.TravelState.new(PistolWeapon.Kind.PISTOL, 2, true))
	weapon.pull_trigger()
	weapon.release_trigger()
	await create_timer(0.65).timeout
	_check(weapon.pistol.ammo == 0 and recoil_kicks.size() == 8, "The last two rounds finish a short burst without a phantom shot")

	weapon.restore_travel_state(PistolWeapon.TravelState.new(PistolWeapon.Kind.PISTOL, 5, true))
	weapon.pull_trigger()
	weapon.release_trigger()
	await physics_frame
	await physics_frame
	player.server_select_quick_slot(0)
	await create_timer(0.55).timeout
	_check(weapon.pistol.ammo == 4 and recoil_kicks.size() == 9, "Holstering cancels the remaining burst rounds")
	player.server_select_quick_slot(2)
	await create_timer(0.55).timeout
	_check(weapon.pistol.burst_enabled and weapon.pistol.ammo == 4, "Redrawing preserves the pistol's burst setting and remaining ammo")
	player._unhandled_input(toggle)
	_check(player._interaction_message == "SEMI" and not weapon.pistol.burst_enabled, "The next toggle returns to SEMI")
	weapon.pull_trigger()
	await create_timer(0.65).timeout
	weapon.release_trigger()
	_check(weapon.pistol.ammo == 3 and recoil_kicks.size() == 10, "Semi fires one round for a held trigger")
	_check(recoil_kicks.size() == 10 and recoil_kicks[0] >= recoil_kicks.back() * 1.70,
		"Burst mode kicks substantially harder than a semi shot")
	if not marks.is_empty():
		var mark := weapon._impact_pool[0]
		var local_impact := visual.to_local(mark.global_position)
		_check(absf(local_impact.z - 0.0215) < 0.003,
			"A mark lands on the visible wall behind its oversized collision")
		wall.position += Vector3(0.7, 0.2, -0.4)
		wall.rotate_y(0.5)
		collision.position.y += 0.3
		visual.position.y += 0.3
		await process_frame
		await process_frame
		_check(mark.visible and mark.global_position.is_equal_approx(visual.to_global(local_impact)),
			"Bullet marks follow the visible surface when the object moves and rotates")
		collision.disabled = true
		await process_frame
		await process_frame
		_check(not mark.visible, "Bullet marks disappear when the struck shape is disabled")
		collision.disabled = false
		await physics_frame
		await physics_frame
		var impact_index := weapon._impact_index
		var muzzle := Transform3D(collision.global_basis, collision.global_position + collision.global_basis.z * 2.0)
		weapon._on_fired(muzzle)
		mark = weapon._impact_pool[impact_index]
		_check(mark.visible, "A new shot marks the re-enabled shape")
		visual.hide()
		await process_frame
		await process_frame
		_check(not mark.visible, "Existing marks disappear when the visible surface is hidden")
		impact_index = weapon._impact_index
		weapon._on_fired(muzzle)
		_check(weapon._impact_index == impact_index, "Invisible collision leaves no mark")
		visual.show()
		var edge := visual.to_global(Vector3(1.894, 0, 2.0))
		weapon._on_fired(Transform3D(visual.global_basis, edge))
		mark = weapon._impact_pool[impact_index]
		_check(mark.visible and mark.global_basis.x.length() < 0.45,
			"Marks shrink at the edge so the disk cannot hang over empty space")
		wall.queue_free()
		await process_frame
		await process_frame
		_check(not mark.visible, "Bullet marks disappear when the object is freed")
	arena.queue_free()
	await process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: %s" % message)
	else:
		_failures += 1
		push_error("FAIL: %s" % message)


func _finish() -> void:
	print("Pistol smoke check: %s" % ("PASS" if _failures == 0 else "%d FAILURES" % _failures))
	quit(0 if _failures == 0 else 1)
