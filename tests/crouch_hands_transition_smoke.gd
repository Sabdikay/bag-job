extends SceneTree
## Camera/body phase and same-frame viewmodel IK through repeated crouches.

var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	for mode: String in ["gesture", "pistol", "ar15"]:
		var player := (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
		world.add_child(player)
		player.set_process(false)
		player.set_physics_process(false)
		if mode == "gesture":
			player.server_taunt(2)
			player.set("_taunt_timer", 100.0)
		else:
			var path := "res://scenes/objects/pistol_weapon.tscn" if mode == "pistol" else "res://scenes/objects/ar15_weapon.tscn"
			var weapon := (load(path) as PackedScene).instantiate() as PistolWeapon
			world.add_child(weapon)
			player.equip_pistol(weapon)
		for frame in range(30):
			player._process(1.0 / 60.0)
		var worst_grip_error: float = 0.0
		var worst_phase_error: float = 0.0
		var worst_camera_step: float = 0.0
		var worst_gesture_step: float = 0.0
		for fps: float in [30.0, 60.0, 144.0]:
			var delta := 1.0 / fps
			for cycle in range(4):
				var previous_camera: float = player.camera.position.y
				var previous_hand := Vector3.INF
				for frame in range(int(fps)):
					player._set_crouching(frame < int(fps * 0.5))
					player._process(delta)
					var expected: float = lerpf(player.STANDING_CAMERA_Y, player.CROUCH_CAMERA_Y, player._crouch_weight)
					worst_phase_error = maxf(worst_phase_error, absf(player.camera.position.y - expected))
					worst_camera_step = maxf(worst_camera_step, absf(player.camera.position.y - previous_camera))
					previous_camera = player.camera.position.y
					if mode != "gesture":
						var hands: PistolHands = player._pistol_hands
						worst_grip_error = maxf(worst_grip_error, hands._right_ik.target.origin.distance_to(player._pistol.right_hand_grip.global_position))
						worst_grip_error = maxf(worst_grip_error, hands._left_ik.target.origin.distance_to(player._pistol.left_hand_grip.global_position))
					else:
						var skeleton: Skeleton3D = player._skeleton
						var hand: Vector3 = player.camera.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("RightHand")).origin)
						if previous_hand.is_finite():
							worst_gesture_step = maxf(worst_gesture_step, hand.distance_to(previous_hand))
						previous_hand = hand
					if DisplayServer.get_name() != "headless" and fps == 30.0 and cycle == 0:
						await process_frame
						if frame in [2, 5, 17, 20]:
							await RenderingServer.frame_post_draw
							root.get_texture().get_image().save_png("/tmp/bag-crouch-%s-%d.png" % [mode, frame])
		_check(worst_phase_error < 0.0001, mode + " camera and body share one transition")
		_check(worst_grip_error < 0.001, mode + " wrists target the current camera frame")
		_check(worst_camera_step < 0.13, mode + " camera has no abrupt height step at 30/60/144 FPS")
		_check(worst_gesture_step < 0.03, mode + " gesture stays smooth relative to camera")
		print(mode, " phase=", worst_phase_error, " IK=", worst_grip_error, " camera step=", worst_camera_step, " gesture step=", worst_gesture_step)
		player.reset_to_spawn()
		var phase: Variant = player.get("_crouch_blend")
		_check(phase != null and is_zero_approx(float(phase)), mode + " reset clears transition")
		player.queue_free()
		await process_frame
	world.queue_free()
	await process_frame
	print("Crouch hands transition failures: ", failures)
	quit(1 if failures else 0)

func _check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		push_error(message)
