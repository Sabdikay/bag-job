extends SceneTree

const STEP := 1.0 / 60.0

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_springs()
	var camera := Camera3D.new()
	var aim := PistolAim.new()
	camera.add_child(aim)
	root.add_child(camera)
	for path in ["res://scenes/objects/pistol_weapon.tscn", "res://scenes/objects/ar15_weapon.tscn"]:
		var weapon := (load(path) as PackedScene).instantiate() as PistolWeapon
		aim.mount_weapon(weapon)
		await process_frame
		await process_frame
		_check_framing(camera, aim, weapon)
		_check_ads(camera, aim, weapon)
		weapon.free()
	camera.free()
	print("Weapon motion smoke check: %s" % ("PASS" if _failures == 0 else "%d FAILURES" % _failures))
	quit(0 if _failures == 0 else 1)


func _check_springs() -> void:
	var motion := WeaponMotionController.new()
	for frame in 10:
		motion.update_motion(STEP, 0.0, Vector2(-0.06, 0.04), Basis.IDENTITY, Basis.IDENTITY)
	_check(motion.position.x < -0.005 and motion.position.y < -0.003 and motion.rotation.z > 0.005,
		"The weapon lags a right and upward camera turn in position and roll")
	for frame in 45:
		motion.update_motion(STEP, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
	_check(motion.position.length() < 0.0001, "Sway settles without idle drift")
	for frame in 10:
		motion.update_motion(STEP, 0.0, Vector2(-0.06, 0.0), Basis.IDENTITY, Basis.IDENTITY)
	var sideways := Basis(Vector3.UP, deg_to_rad(45.0))
	motion.update_motion(STEP, 0.0, Vector2(-0.06, 0.0), Basis.IDENTITY, sideways)
	_check(absf((sideways * motion.position).z) < 0.0001, "Turning the weapon cannot turn stored sideways sway into a depth shift")
	motion.reset()
	var peak_sway := 0.0
	var peak_roll := 0.0
	for frame in 42:
		var turn := Vector2(1.6 if frame % 6 < 3 else -1.6, 0.0)
		motion.update_motion(STEP, 0.0, turn, Basis.IDENTITY, Basis.IDENTITY)
		peak_sway = maxf(peak_sway, motion.position.length())
		peak_roll = maxf(peak_roll, absf(motion.rotation.z))
	_check(peak_sway > 0.003 and peak_sway < 0.024 and peak_roll < deg_to_rad(2.2),
		"Alternating hard turns retain a bounded sway and roll")
	for frame in 24:
		motion.update_motion(STEP, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
	_check(motion.position.length() < 0.0002, "A sudden mouse stop settles without a long tail")
	motion.reset()
	motion.bob_amplitude = 0.0
	var travel := Vector3.ZERO
	motion.sample_movement(travel, true, STEP)
	for frame in 12:
		travel += Vector3(1.0, 0.0, -1.0) * (frame + 1) * 0.2 * STEP
		motion.sample_movement(travel, true, STEP)
		motion.update_motion(STEP, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
	_check(motion.position.z > 0.004 and motion.position.x < -0.004,
		"Measured forward and lateral acceleration pulls the weapon back and to the side")
	for frame in 12:
		motion.sample_movement(travel, true, STEP)
		motion.update_motion(STEP, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
	_check(motion.position.z < -0.004 and motion.position.x > 0.004, "Stopping reverses the weight transfer")
	for direction: float in [-1.0, 1.0]:
		var peak_transfer := 0.0
		for frame in 12:
			travel.x += 2.4 * direction * STEP
			motion.sample_movement(travel, true, STEP)
			motion.update_motion(STEP, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
			peak_transfer = maxf(peak_transfer, -motion.position.x * direction)
		_check(peak_transfer > 0.008, "Strafe changes transfer the weapon against the acceleration")
	motion.movement_inertia = 0.0
	motion.bob_amplitude = 0.014
	var walk := _bob_travel(motion, 4.0)
	var run := _bob_travel(motion, 6.5)
	_check(walk > 0.1 and run > walk * 1.15, "Faster actual ground travel increases bob cadence and amplitude")

	motion.reset()
	motion.backward_inertia_limit = 0.005
	motion.add_recoil()
	motion.update_motion(1.0 / 30.0, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
	var light_kick := motion.position.z
	_check(light_kick > 0.01, "The depth limit on handling motion leaves room for the shot impulse")
	motion.update_motion(2.0 / 15.0, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
	var long_frame_pose := motion.transform
	for fps: int in [30, 60, 144]:
		motion.reset()
		motion.add_recoil()
		for frame in roundi(fps / 6.0):
			motion.update_motion(1.0 / fps, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
		_check(motion.transform.is_equal_approx(long_frame_pose),
			"Recoil at %d FPS agrees with the long-frame solution" % fps)
	motion.reset()
	motion.weapon_mass = 3.0
	motion.add_recoil()
	motion.update_motion(1.0 / 30.0, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
	_check(motion.position.z > 0.0 and motion.position.z < light_kick * 0.7,
		"A heavier weapon moves less under the same impulse")
	motion.free()


func _bob_travel(motion: WeaponMotionController, speed: float) -> float:
	motion.reset()
	var travel := 0.0
	for frame in 120:
		var before := motion.position
		motion.sample_movement(Vector3.FORWARD * (speed * STEP * frame), true, STEP)
		motion.update_motion(STEP, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
		travel += before.distance_to(motion.position)
	return travel


func _check_ads(camera: Camera3D, aim: PistolAim, weapon: PistolWeapon) -> void:
	aim.reset_aim()
	aim.update_pose(2.0, true)
	var muzzle := weapon.find_child("Muzzle", true, false) as Node3D
	var before := weapon.get_ballistic_transform(muzzle.global_transform)
	var sight := weapon.iron_sight.global_position
	var camera_pose := camera.global_transform
	weapon.motion.add_recoil()
	for frame in 6:
		weapon.motion.sample_movement(Vector3(0.03, 0.0, -0.04) * frame, true, STEP)
		aim.record_camera_turn(Vector2(-0.06, 0.04))
		aim.update_pose(STEP, true)
	var shot := weapon.get_ballistic_transform(muzzle.global_transform)
	var sight_shift := weapon.iron_sight.global_position - sight
	_check(camera.global_transform.is_equal_approx(camera_pose) and shot.is_equal_approx(before),
		"%s view motion preserves the camera and ballistic transforms" % weapon.display_name)
	_check(absf(sight_shift.z) > 0.001 and Vector2(sight_shift.x, sight_shift.y).length() < 0.0001
		and muzzle.global_basis.z.angle_to(shot.basis.z) < 0.0001,
		"%s ADS still moves while the sights and shot direction stay aligned" % weapon.display_name)


func _check_framing(camera: Camera3D, aim: PistolAim, weapon: PistolWeapon) -> void:
	var muzzle := weapon.find_child("Muzzle", true, false) as Node3D
	var screen := camera.get_viewport().get_visible_rect().grow(-8.0)
	var anchors: Array[Node3D] = [muzzle, weapon.right_hand_grip, weapon.left_hand_grip]
	for direction: float in [-1.0, 1.0]:
		aim.reset_aim()
		aim.apply_look(Vector2(direction * PI, 0.0), false)
		aim.update_pose(0.4, false)
		var framed := true
		for anchor in anchors:
			framed = framed and screen.has_point(camera.unproject_position(anchor.global_position))
		_check(framed, "%s keeps the muzzle and both grips visible at the end of a wide sweep" % weapon.display_name)
		var shot := weapon.get_ballistic_transform(muzzle.global_transform)
		var expected := aim.get_aim_direction(aim.get_aim_offset())
		_check((-shot.basis.z).angle_to(expected) < 0.001, "%s retains its shot direction through the visual yaw limit" % weapon.display_name)
		if weapon.kind == PistolWeapon.Kind.AR15:
			var motion := weapon.motion
			var stock_depth := INF
			for side: float in [-1.0, 1.0]:
				var corner := motion.stock_rear_point + Vector3.RIGHT * motion.stock_half_width * side
				stock_depth = minf(stock_depth, -camera.to_local(motion.to_global(corner)).z)
			var visible_bore := camera.global_basis.inverse() * -muzzle.global_basis.z
			var visible_yaw := absf(atan2(visible_bore.x, -visible_bore.z))
			_check(stock_depth > 0.19 and visible_yaw < deg_to_rad(42.0), "The rifle keeps its stock clear and its visual yaw restrained")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
