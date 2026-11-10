extends SceneTree
## Repeated moving/turning crouches must not feed solved feet back into animation.

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var player := (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	var worst_foot_error: float = 0.0
	var worst_hip_error: float = 0.0
	var worst_target_distance: float = 0.0
	var minimum_knee_forward: float = INF
	var worst_foot_angle: float = 0.0
	for frame: int in range(1440):
		var phase: int = frame % 240
		player.is_crouching = phase < 180
		player.locomotion_animation = &"Walk_loop" if phase < 120 else &"Idle_loop"
		player.position = Vector3(sin(frame * 0.02) * 5.0, 0.0, cos(frame * 0.02) * 5.0)
		player.rotation.y = frame * 0.025
		player.camera.rotation.x = sin(frame * 0.03) * 1.3
		player._process(1.0 / 60.0)
		await process_frame
		var skeleton: Skeleton3D = player._skeleton
		var hip: Vector3 = skeleton.get_bone_pose_position(player._bone_hips)
		worst_hip_error = maxf(worst_hip_error, absf(hip.y))
		for side: String in ["left", "right"]:
			var target: Node3D = player.get("_" + side + "_foot_target")
			var bone: int = player.get("_bone_" + side + "_foot")
			var foot: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
			if player._crouch_weight > 0.99:
				var foot_basis: Basis = (skeleton.global_transform * skeleton.get_bone_global_pose(bone)).basis.orthonormalized()
				worst_foot_angle = maxf(worst_foot_angle, foot_basis.get_rotation_quaternion().angle_to(target.global_basis.orthonormalized().get_rotation_quaternion()))
				worst_target_distance = maxf(worst_target_distance, target.global_position.distance_to(player.global_position))
				worst_foot_error = maxf(worst_foot_error, foot.distance_to(target.global_position))
				var upper: int = player.get("_bone_" + side + "_upper_leg")
				var lower: int = player.get("_bone_" + side + "_lower_leg")
				var thigh: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(upper).origin)
				var knee: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(lower).origin)
				var leg_axis: Vector3 = (foot - thigh).normalized()
				var bend: Vector3 = knee - thigh - leg_axis * (knee - thigh).dot(leg_axis)
				minimum_knee_forward = minf(minimum_knee_forward, bend.dot(-player.global_basis.z))
		if not hip.is_finite():
			failures += 1
	print("Pose regression: foot error=%.4f, hip magnitude=%.4f, target distance=%.4f" % [worst_foot_error, worst_hip_error, worst_target_distance])
	_check(worst_foot_error < 0.12, "Solved feet remain near animated targets after walking and turning")
	_check(worst_hip_error < 1.6, "Hip offset does not accumulate across crouch cycles")
	_check(worst_target_distance < 1.5, "Foot targets remain attached to the moving player")
	print("Minimum forward knee bend: %.4f" % minimum_knee_forward)
	_check(minimum_knee_forward > 0.005, "Both knees bend forward through full turns")
	_check(worst_foot_angle < 0.01, "Feet preserve animated orientation instead of rotating 180 degrees")
	player.is_crouching = false
	player.locomotion_animation = &"Idle_loop"
	for frame: int in range(30):
		player._process(1.0 / 60.0)
		await process_frame
	_check(is_zero_approx(player._crouch_weight), "Standing clears crouch after repeated cycles")
	world.queue_free()
	await process_frame
	print("Crouch pose regression: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)
