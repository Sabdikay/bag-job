extends SceneTree
## Run with: godot --headless --path . --script res://tests/pistol_smoke.gd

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
	_check(room.has_node("Props/PistolStand/Weapon/CartoonPistol"), "Pistol scene is present")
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
	_check(not crosshair.visible, "The interaction crosshair is hidden while armed")
	var base_fov := camera.fov
	var hip_position := mount.position
	var camera_forward := -camera.global_basis.z
	var small_motion := Vector2(-0.06, 0.04)
	_check(mount.apply_look(small_motion, false).is_zero_approx(), "Small motions steer the pistol without turning the camera")
	mount.update_pose(0.0, false)
	var muzzle_forward := -weapon.pistol.get_aim_transform().basis.z.normalized()
	_check(muzzle_forward.angle_to(camera_forward) > 0.04, "The muzzle can point away from the center of the camera")
	var large_motion := Vector2(-1.0, 0.0)
	mount.apply_look(large_motion, false)
	_check(mount.apply_look(large_motion, false).is_equal_approx(large_motion), "Further motion at the aim limit turns the camera")
	_check(mount.apply_look(-small_motion, false).is_zero_approx(), "Reversing direction steers the pistol back inside the aim limit")
	mount.update_pose(0.0, false)
	muzzle_forward = -weapon.pistol.get_aim_transform().basis.z.normalized()
	var shots: Array[Transform3D] = []
	weapon.pistol.fired.connect(func(muzzle: Transform3D) -> void: shots.append(muzzle))
	# Keep the aim check independent of audio playback during test shutdown.
	weapon.shot_audio.stream = null
	weapon.pull_trigger()
	await create_timer(0.2).timeout
	_check(shots.size() == 1 and (-shots[0].basis.z.normalized()).is_equal_approx(muzzle_forward), "The shot follows the offset barrel")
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
	safe.release_carrier(player)
	await process_frame
	await process_frame
	_check(mount.visible and hands.visible, "Releasing the safe restores the two-handed pistol grip")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: %s" % message)
	else:
		_failures += 1
		push_error("FAIL: %s" % message)


func _finish() -> void:
	print("Pistol smoke check: %s" % ("PASS" if _failures == 0 else "%d FAILURES" % _failures))
	quit(0 if _failures == 0 else 1)
