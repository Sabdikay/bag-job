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
	for path in ["res://scenes/objects/pistol_weapon.tscn", "res://scenes/objects/ar15_weapon.tscn",
			"res://scenes/objects/revolver_weapon.tscn"]:
		var weapon := (load(path) as PackedScene).instantiate() as PistolWeapon
		aim.mount_weapon(weapon)
		await process_frame
		await process_frame
		if not weapon is RevolverWeapon:
			_check_framing(camera, aim, weapon)
			_check_ads(camera, aim, weapon)
		_check_ads_turns(camera, aim, weapon)
		await _check_obstruction(aim, weapon)
		aim.restore_weapon_shadows()
		weapon.free()
	_check_freed_mesh_cleanup(aim)
	camera.free()
	print("Weapon motion smoke check: %s" % ("PASS" if _failures == 0 else "%d FAILURES" % _failures))
	quit(0 if _failures == 0 else 1)


func _check_freed_mesh_cleanup(aim: PistolAim) -> void:
	var weapon := preload("res://scenes/objects/pistol_weapon.tscn").instantiate() as PistolWeapon
	var original_material := StandardMaterial3D.new()
	var transient := MeshInstance3D.new()
	transient.mesh = BoxMesh.new()
	transient.material_override = original_material
	weapon.add_child(transient)
	var retained := MeshInstance3D.new()
	retained.mesh = BoxMesh.new()
	retained.set_surface_override_material(0, original_material)
	retained.layers = 2
	retained.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	weapon.add_child(retained)
	aim.mount_weapon(weapon)
	_check(retained.layers == PlayerViewLayers.FIRST_PERSON
		and retained.get_surface_override_material(0) != original_material,
		"Mounting applies first-person layers and copies the original material")
	transient.free()
	aim.restore_weapon_shadows()
	_check(retained.layers == 2 and retained.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		and retained.get_surface_override_material(0) == original_material,
		"Holstering still restores the surviving mesh after a mounted mesh is freed")
	weapon.free()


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
	motion.reset()
	var resting_offset := Vector3(0.0007, 0.0005, 0.0006)
	for frame in 32:
		motion.sample_movement(resting_offset if frame % 2 == 0 else Vector3.ZERO, true, STEP)
		motion.update_motion(STEP, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
	_check(motion.transform.is_equal_approx(Transform3D.IDENTITY),
		"Small grounded contact corrections leave the weapon steady")
	motion.movement_inertia = 0.0
	motion.bob_amplitude = 0.014
	var walk := _bob_travel(motion, 4.0)
	var run := _bob_travel(motion, 6.5)
	_check(walk > 0.1 and run > walk * 1.15, "Faster actual ground travel increases bob cadence and amplitude")

	motion.reset()
	motion.backward_inertia_limit = 0.005
	motion.recoil_yaw_randomness = 0.0
	motion.recoil_roll_impulse = 0.0
	motion.camera_yaw_randomness = 0.0
	motion.add_recoil()
	motion.update_motion(1.0 / 30.0, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
	var light_kick := motion.position.z
	_check(light_kick > 0.01, "The depth limit on handling motion leaves room for the shot impulse")
	motion.update_motion(2.0 / 15.0, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
	var long_frame_pose := motion.transform
	var long_frame_camera := motion.get_camera_recoil_basis()
	for fps: int in [30, 60, 144]:
		motion.reset()
		motion.add_recoil()
		for frame in roundi(fps / 6.0):
			motion.update_motion(1.0 / fps, 0.0, Vector2.ZERO, Basis.IDENTITY, Basis.IDENTITY)
		_check(motion.transform.is_equal_approx(long_frame_pose)
			and motion.get_camera_recoil_basis().is_equal_approx(long_frame_camera),
			"Weapon and camera recoil at %d FPS agree with the long-frame solution" % fps)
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
	var label := weapon.display_name
	var motion := weapon.motion
	aim.reset_aim()
	aim.update_pose(2.0, true)
	var muzzle := weapon.find_child("Muzzle", true, false) as Node3D
	var before := camera.global_transform.affine_inverse() * weapon.get_ballistic_transform(muzzle.global_transform)
	var sight := camera.to_local(weapon.iron_sight.global_position)
	var sight_on_screen := camera.unproject_position(weapon.iron_sight.global_position)
	var fov := camera.fov
	motion.add_recoil()
	aim.update_pose(0.05, true)
	var camera_kick := motion.get_camera_recoil_basis()
	camera.basis = camera_kick
	var shot := camera.global_transform.affine_inverse() * weapon.get_ballistic_transform(muzzle.global_transform)
	var sight_shift := camera.to_local(weapon.iron_sight.global_position) - sight
	var weapon_pitch := motion.rotation.x
	var camera_pitch := camera_kick.get_euler().x
	_check(sight_shift.y > 0.004 and sight_shift.z > 0.015
		and camera.unproject_position(weapon.iron_sight.global_position).y < sight_on_screen.y - 2.0,
		"%s kicks back and lifts its sights on screen in ADS" % label)
	_check(camera_pitch > deg_to_rad(0.15) and camera_pitch < weapon_pitch * 0.35 and is_equal_approx(camera.fov, fov),
		"%s gives the camera a smaller kick without changing ADS zoom" % label)
	_check(shot.is_equal_approx(before), "%s shot trajectory follows the camera without inheriting visual weapon recoil" % label)

	var ads_kick := motion.get_recoil_translation().z
	aim.update_pose(0.025, true)
	var remaining_kick := motion.get_recoil_translation().z
	motion.add_recoil()
	_check(is_equal_approx(motion.get_recoil_translation().z, remaining_kick), "%s adds its next impulse without snapping" % label)
	aim.update_pose(0.05, true)
	_check(motion.get_recoil_translation().z > ads_kick and motion.get_camera_recoil_basis().get_euler().x > camera_pitch,
		"%s stacks successive shots on the weapon and camera springs" % label)

	var before_release := camera.to_local(weapon.iron_sight.global_position)
	aim.update_pose(0.001, false)
	_check(camera.to_local(weapon.iron_sight.global_position).distance_to(before_release) < 0.012,
		"%s blends out of ADS with recoil in flight" % label)
	aim.update_pose(0.04, false)
	var before_reaim := camera.to_local(weapon.iron_sight.global_position)
	aim.update_pose(0.001, true)
	_check(camera.to_local(weapon.iron_sight.global_position).distance_to(before_reaim) < 0.012,
		"%s blends back into ADS without a transform jump" % label)
	aim.update_pose(0.5, true)
	camera.basis = motion.get_camera_recoil_basis()
	_check(camera.basis.is_equal_approx(Basis.IDENTITY) and camera.to_local(weapon.iron_sight.global_position).distance_to(sight) < 0.001,
		"%s settles back to centered ADS after the burst" % label)

	aim.reset_aim()
	motion.add_recoil()
	aim.update_pose(0.05, false)
	_check(motion.get_recoil_translation().z > ads_kick * 1.1 and is_equal_approx(motion.get_camera_recoil_basis().get_euler().x, camera_pitch),
		"%s has a stronger visual kick from the hip and the same camera pitch impulse" % label)
	camera.basis = Basis.IDENTITY


func _check_ads_turns(camera: Camera3D, aim: PistolAim, weapon: PistolWeapon) -> void:
	aim.reset_aim()
	aim.apply_look(Vector2(0.55, 0.12), false)
	for frame: int in 30:
		aim.update_pose(STEP, false)
	var worst := 0.0
	for frame: int in 90:
		var turn := aim.apply_look(Vector2(0.09 if frame % 10 < 5 else -0.09, 0.03), true)
		aim.record_camera_turn(turn)
		aim.update_pose(STEP, true)
		if frame >= 24:
			var sight := camera.to_local(weapon.iron_sight.global_position)
			worst = maxf(worst, Vector2(sight.x, sight.y).length())
	_check(worst < 0.002 and aim.get_aim_offset().length() < 0.002,
		"%s keeps the sights centered during fast aimed turns" % weapon.display_name)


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


func _check_obstruction(aim: PistolAim, weapon: PistolWeapon) -> void:
	var muzzle := weapon.find_child("Muzzle", true, false) as Node3D
	var wall := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 2.0, 0.04)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	wall.add_child(collision)
	root.add_child(wall)
	for aiming: bool in [false, true]:
		aim.reset_aim()
		aim.update_pose(2.0, aiming)
		var extended := muzzle.global_position
		var grip := weapon.right_hand_grip.global_position
		var grip_span := grip.distance_to(extended)
		wall.position.z = extended.z + (0.10 if aiming else 0.18)
		await physics_frame
		await physics_frame
		aim.sample_obstruction()
		aim.update_pose(STEP, aiming)
		var held := muzzle.global_position
		_check(held.z > extended.z and not grip.is_equal_approx(weapon.right_hand_grip.global_position)
			and is_equal_approx(grip_span, held.distance_to(weapon.right_hand_grip.global_position)),
			"%s tucks the whole grip at a thin wall (ADS %s)" % [weapon.display_name, aiming])
		if aiming:
			var camera := aim.get_parent() as Camera3D
			var sight := camera.to_local(weapon.iron_sight.global_position)
			_check(aim.get_visible_ads_weight() > 0.98 and Vector2(sight.x, sight.y).length() < 0.003,
				"%s retracts straight back with the sights centered when there is room" % weapon.display_name)
		aim.sample_obstruction()
		aim.update_pose(STEP, aiming)
		_check(muzzle.global_position.is_equal_approx(held), "Holding against the wall keeps the weapon steady")
		wall.position.z = -0.075
		await physics_frame
		await physics_frame
		aim.sample_obstruction()
		aim.update_pose(STEP, aiming)
		var camera := aim.get_parent() as Camera3D
		var framed := aim.get_pullback() > 0.9
		for anchor: Node3D in [muzzle, weapon.right_hand_grip, weapon.left_hand_grip]:
			framed = framed and camera.to_local(anchor.global_position).z < -0.20 and camera.is_position_in_frustum(anchor.global_position)
		_check(framed, "The muzzle and both grips stay in frame at full contact")
		if aiming:
			_check(aim.get_visible_ads_weight() < 0.2 and camera.fov > aim._base_fov - 1.6,
				"Full contact releases the zoom while the gun is lowered")
		var tucked_height := camera.to_local(weapon.right_hand_grip.global_position).y
		aim.update_pose(STEP, aiming, false, 0.0, 0.45)
		_check(aim.get_pullback() > 0.9
			and camera.to_local(weapon.right_hand_grip.global_position).y < tucked_height - 0.15,
			"%s can lower its grip while tucked against the wall" % weapon.display_name)
		aim.update_pose(STEP, aiming)
		held = muzzle.global_position
		wall.position.z = -4.0
		await physics_frame
		await physics_frame
		aim.sample_obstruction()
		aim.update_pose(STEP, aiming)
		_check(muzzle.global_position.z < held.z and muzzle.global_position.z > extended.z,
			"Leaving cover eases the weapon forward")
		aim.update_pose(2.0, aiming)
		_check(muzzle.global_position.is_equal_approx(extended), "The original weapon pose is restored")
		if aiming:
			_check(aim.get_visible_ads_weight() > 0.98, "Held aim restores automatically when the wall clears")

	aim.reset_aim()
	aim.update_pose(STEP, false)
	var hip_muzzle := muzzle.global_position
	shape.size = Vector3(0.04, 0.08, 0.04)
	wall.collision_layer = CarryableLoot.PHYSICS_LAYER
	wall.position = hip_muzzle + Vector3(0.055, 0.0, 0.0)
	await physics_frame
	await physics_frame
	aim.sample_obstruction()
	aim.update_pose(STEP, false)
	_check(aim.get_pullback() > 0.02 and muzzle.global_position.distance_to(hip_muzzle) > 0.01,
		"%s clears the edge of an off-center physical prop" % weapon.display_name)
	# A weapon swapped out beside cover can still carry a tucked transform at
	# the next mount. Redrawing must use its authored anchors even in this state.
	aim.update_pose(STEP, false, false, 0.0, 0.25)
	aim.restore_weapon_shadows()
	aim.mount_weapon(weapon)
	wall.position.z = -4.0
	await physics_frame
	await physics_frame
	aim.sample_obstruction()
	aim.update_pose(2.0, true)
	var redrawn_sight := (aim.get_parent() as Camera3D).to_local(weapon.iron_sight.global_position)
	_check(Vector2(redrawn_sight.x, redrawn_sight.y).length() < 0.001
		and aim._grip_pivot.distance_to(weapon.motion.to_local(weapon.right_hand_grip.global_position)) < 0.001,
		"%s retains centered sights and its grip reference after a tucked redraw" % weapon.display_name)
	wall.free()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
