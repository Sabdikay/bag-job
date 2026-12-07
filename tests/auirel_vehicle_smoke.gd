extends SceneTree
## Godot --headless --fixed-fps 60 --path . --script res://tests/auirel_vehicle_smoke.gd

const PlayerSettings := preload("res://scripts/game_settings.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(418)
	var scene := load("res://scenes/levels/auirel.tscn") as PackedScene
	var level := scene.instantiate() as Node3D
	# The lane test supplies its own pedestrian so the obstruction is repeatable.
	level.get_node("PoliceDispatch").free()
	level.get_node("Population").free()
	root.add_child(level)
	current_scene = level
	var actor := level.get_node("TestPlayer") as CharacterBody3D
	var vehicles := level.get_node("Vehicles")
	var parked := vehicles.get_node("ParkedCar") as StreetCar
	var route := vehicles.get_node("DistrictLane") as Path3D
	var traffic := route.get_node("TrafficCar") as StreetCar
	await _frames(95)
	_check(parked.freeze and parked.global_position.y > -0.10, "Unoccupied sedan settles on its suspension and parks")
	_check(traffic.driver != null and traffic.driver.get_parent() == traffic.visuals.seat, "Office worker occupies the traffic driver's seat")
	_check(traffic.audio.engine.playing and traffic.audio.engine.bus == &"SFX"
		and (traffic.audio.engine.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "Traffic runs a spatial engine loop")
	_check(parked.registration != traffic.registration, "The two Auirel cars have distinct registrations")
	for car: StreetCar in [parked, traffic]:
		var front := car.visuals.get_node("FrontPlate") as Label3D
		var rear := car.visuals.get_node("RearPlate") as Label3D
		_check(front.text == car.registration and rear.text == car.registration, "Both number plates display " + car.registration)
		_check(car.visuals._mirrors.size() == 2 and car.visuals._mirrors[0].get_parent().name == &"Door_FL"
			and car.visuals._mirrors[1].get_parent().name == &"Door_FR", "Both mirror faces follow their front-door hinges")
	await _check_traffic(level, route, traffic)
	await _check_player(level, actor, parked)
	print("Auirel vehicle smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_traffic(level: Node3D, route: Path3D, car: StreetCar) -> void:
	var pedestrian := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.75
	capsule.radius = 0.32
	collider.shape = capsule
	pedestrian.add_child(collider)
	level.add_child(pedestrian)
	pedestrian.global_position = car.global_position + car.global_basis.z * 9.0 + Vector3.UP * 0.95
	var initial_position := car.global_position
	await _frames(190)
	_check(car.is_stopped() and car.global_position.distance_to(pedestrian.global_position) > 2.5
		and car.global_position.distance_to(initial_position) > 1.0, "Traffic slows and stops before a person in its lane")
	pedestrian.queue_free()
	var previous := route._progress as float
	var lap := false
	var north := false
	var south := false
	var stayed_on_road := true
	var wheel_turned := false
	for frame: int in 8400:
		await physics_frame
		var point := car.global_position
		var offset := route._progress as float
		lap = lap or (previous > 290.0 and offset < 18.0)
		previous = offset
		north = north or point.z < -30.0
		south = south or point.z > 29.0
		stayed_on_road = stayed_on_road and point.y > -0.4 and point.y < 0.25 and car.global_basis.y.y > 0.94
		wheel_turned = wheel_turned or absf(car._wheels[0].get_rpm()) > 30.0
		if lap:
			break
	_check(lap and north and south and stayed_on_road,
		"Traffic yields, resumes, and completes the district loop upright (progress %.1f m)" % previous)
	_check(wheel_turned, "Traffic wheels spin with road speed")


func _check_player(level: Node3D, actor: CharacterBody3D, car: StreetCar) -> void:
	var session := car.get_node("Session") as StreetCarSession
	for door: String in StreetCarVisuals.DOORS:
		var mesh := car.visuals.model.get_node("Door_" + door) as Node3D
		car.toggle_door(door, true)
		await _frames(37)
		_check(absf(mesh.rotation_degrees.y) > 60.0, "%s swings out on its own hinge" % door)
		car.toggle_door(door, false)
		await _frames(28)
		_check(is_zero_approx(mesh.rotation.y), "%s latches shut" % door)
	var traffic := level.get_node("Vehicles/DistrictLane/TrafficCar") as StreetCar
	var traffic_paint: Color = traffic.visuals._mats[&"paint"].albedo_color
	var boundary := level.get_node("PlayerBoundaries") as StaticBody3D
	var crossing := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-41.3, 0.2, 4.65))
	var crossing_motion := Vector3.LEFT * 7.0
	_check(not traffic.test_move(crossing, crossing_motion), "AI traffic can drive through the player boundary")
	for index: int in StreetCarVisuals.COLORS.size():
		car.visuals.set_paint(index)
		_check(car.visuals._mats[&"paint"].albedo_color.is_equal_approx(StreetCarVisuals.COLORS[index]), "Paint variant %s applies" % StreetCarVisuals.COLOR_NAMES[index])
	_check(traffic.visuals._mats[&"paint"].albedo_color == traffic_paint, "Respraying one sedan leaves the other car's paint intact")

	var weapon := preload("res://scenes/objects/pistol_weapon.tscn").instantiate() as PistolWeapon
	actor.equip_pistol(weapon)
	var parked_pose := car.global_transform
	for avatar: int in [0, 1, 2, PlayerSettings.Avatar.COLE]:
		actor._request_avatar(avatar)
		if avatar != PlayerSettings.Avatar.COOL_GUY:
			# Each run needs the same open lane beside the driver door.
			car.place_on_road(parked_pose)
		for frame: int in 3:
			await physics_frame
		actor.robber_mask_on = true
		if not await _enter(actor, car):
			return
		var seated_mask := session._avatar.find_child("CH_BalaclavaDown", true, false) as MeshInstance3D
		_check(seated_mask != null and seated_mask.visible and seated_mask.layers == PlayerViewLayers.EXTERNAL_BODY,
			"Avatar %d wears the selected balaclava in the driver's seat" % avatar)
		var visual := session._avatar as AnimatedPlayerVisual
		if avatar >= PlayerSettings.Avatar.DEX:
			_check(visual != null and visual.animator.assigned_animation == &"CarEnter", "Avatar %d uses his authored car entry" % avatar)
		await _frames(84)
		if visual != null:
			_check(visual.animator.current_animation == &"Drive", "Avatar %d plays his seated driving animation" % avatar)
		var barrier_hit := KinematicCollision3D.new()
		_check(car.test_move(crossing, crossing_motion, barrier_hit) and barrier_hit.get_collider() == boundary,
			"The vehicle stops at the boundary while driven by avatar %d" % avatar)
		var skeleton := session._avatar.find_child("Skeleton3D", true, false) as Skeleton3D
		var wrist_errors: Array[float] = []
		session._avatar_pose.modification_processed.connect(func() -> void:
			for side: int in [1, -1]:
				var bone := "LeftHand" if side > 0 else "RightHand"
				var wrist := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))
				wrist_errors.append(wrist.origin.distance_to(car.visuals.wheel_grip(side).origin))
		, CONNECT_ONE_SHOT)
		await _frames(3)
		var worst := 1.0 if wrist_errors.is_empty() else float(wrist_errors.max())
		_check(worst < 0.07, "Avatar %d reaches both wheel grips (%.3f m max error)" % [avatar, worst])
		_check(session.driving_camera.current and actor._collision_shape().disabled
			and actor._pistol == weapon and not actor.pistol_mount.visible, "Avatar %d takes over the camera and puts the weapon away" % avatar)
		var curb: StaticBody3D
		if avatar != PlayerSettings.Avatar.COOL_GUY:
			await _check_driving(session, car)
		if visual is ColeVisual:
			await _check_cole_driving_styles(session, visual)
		if avatar == 1:
			await _check_blocked_exit(level, session, car)
			curb = _place_exit_curb(level, car)
			await _frames(3)
		actor._health = 70.0
		session.leave()
		if visual != null and session._transitioning and car.to_local(session._find_exit()).x >= 0.0:
			await _frames(17)
			_check(visual.animator.assigned_animation == &"CarExit", "Avatar %d samples his authored car exit" % avatar)
		for frame: int in 75:
			await physics_frame
			if session.occupant == null:
				break
		if session.occupant == null:
			car._hit_actor(actor, 9.0, Vector3.BACK, Vector3.BACK * 9.0)
		await _frames(30)
		_check(session.occupant == null and actor.camera.current and not actor._collision_shape().disabled
			and actor._pistol == weapon and actor._body_model.visible, "Avatar %d exits and regains on-foot controls with the same weapon" % avatar)
		_check(actor._health == 70.0 and not actor._vehicle_tumbling() and not actor._is_dead,
			"Avatar %d exits without damage or a delayed impact from the same car" % avatar)
		_check(actor.is_on_floor(), "Avatar %d stands on the road after exiting" % avatar)
		_check((car.collision_mask & boundary.collision_layer) == 0,
			"The car releases the player boundary mask after exit")
		if is_instance_valid(curb) and session.occupant == null:
			_check(car.to_local(actor.global_position).x > 1.97, "Exit skips the curb seam and uses firm ground on the driver side")
			await _check_walk_away(actor, car)
		if is_instance_valid(curb):
			curb.queue_free()


func _check_cole_driving_styles(session: StreetCarSession, cole: ColeVisual) -> void:
	session.set_physics_process(false)
	var pose := session._avatar_pose
	pose.driving_clip = cole.update_driving_pose(11.0, 0.0, ColeVisual.CRUISE_DELAY + 0.1)
	await _frames(20)
	_check(cole.animator.current_animation == &"DriveCruise" and pose._wheel_weights == Vector2(0, 1),
		"Cole cruises with his right hand on the wheel")
	await _check_cole_wheel_grip(pose, -1, StreetCarDriverPose.CRUISE_GRIP_ANGLE, &"RightHand")
	pose.driving_clip = cole.update_driving_pose(-2.0, 0.0, 0.016)
	await _frames(20)
	_check(cole.animator.current_animation == &"Reverse" and pose._wheel_weights == Vector2(1, 0),
		"Cole looks back and steers with his left hand while reversing")
	await _check_cole_wheel_grip(pose, 1, StreetCarDriverPose.REVERSE_GRIP_ANGLE, &"LeftHand")
	cole.start_driving()
	pose.driving_clip = &"Drive"
	session.set_physics_process(true)


func _check_cole_wheel_grip(pose: StreetCarDriverPose, side: int, angle: float, bone: StringName) -> void:
	await pose.modification_processed
	var skeleton := pose.get_skeleton()
	var wrist := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
	var error := wrist.distance_to(pose.visuals.wheel_grip(side, angle).origin)
	_check(error < 0.02, "Cole keeps wheel contact during %s (%.3f m error)" % [pose.driving_clip, error])


func _enter(actor: CharacterBody3D, car: StreetCar) -> bool:
	var door := car.get_node("DoorFL") as Area3D
	actor.global_position = car.to_global(Vector3(2.30, 0.14, 0.30))
	var direction := door.global_position - (actor.global_position + Vector3.UP * 1.42)
	actor._look_yaw = atan2(-direction.x, -direction.z)
	actor._look_pitch = atan2(direction.y, Vector2(direction.x, direction.z).length())
	await _frames(3)
	actor.interaction_ray.force_raycast_update()
	var picked_door: bool = actor.interaction_ray.get_collider() == door
	_check(picked_door, "The normal interaction ray picks the driver's door")
	if picked_door:
		actor._request_interaction()
	var entered: bool = car.get_node("Session").occupant == actor
	_check(entered, "E through the normal interaction path enters the sedan")
	return entered


func _check_driving(session: StreetCarSession, car: StreetCar) -> void:
	var camera := session.driving_camera
	camera.switch_view()
	await _frames(2)
	_check(camera.mode == StreetCarCamera.View.INTERIOR and car.to_local(camera.global_position).y < 1.5, "Interior camera rides inside the cabin")
	var driver_mirror := car.visuals._mirrors[0]
	var passenger_mirror := car.visuals._mirrors[1]
	_check(driver_mirror.is_processing() and driver_mirror._camera.global_basis.z.dot(car.global_basis.z) > 0.8,
		"Driver-side mirror refreshes a rear-facing view")
	camera.orbit(Vector2(320.0, 0.0))
	await _frames(2)
	_check(passenger_mirror.is_processing() and passenger_mirror._camera.global_basis.z.dot(car.global_basis.z) > 0.8,
		"Looking right activates the passenger-side mirror")
	camera.switch_view()
	await _frames(2)
	_check(car.visuals._mirrors.all(func(mirror: StreetCarMirror) -> bool: return not mirror.is_processing()),
		"Leaving the cabin view stops both live mirror updates")
	_check(camera.mode == StreetCarCamera.View.BONNET and car.to_local(camera.global_position).z > 1.0, "Bonnet camera mounts over the hood")
	camera.switch_view()
	car.visuals.headlights_on = true
	car.visuals.hazards = true
	car.audio.honk()
	await _frames(3)
	_check(car.visuals.get_node("Headlights").visible and car.visuals._mats[&"left"].emission_energy_multiplier > 3.0
		and car.visuals._mats[&"right"].emission_energy_multiplier > 3.0, "Headlight beams and both hazard lamps illuminate")
	_check(car.audio.horn.playing, "Horn plays through the spatial sound emitter")

	# Drive the same vehicle input interface while headless, where mouse capture is unavailable.
	session.set_physics_process(false)
	var start := car.global_position
	var idle_pitch := car.audio.engine.pitch_scale
	car.set_drive(1.0, 0.28)
	await _frames(105)
	_check(car.global_position.distance_to(start) > 3.5 and car.forward_speed() > 3.0
		and absf(car.steering) > 0.06 and car.audio.tires.playing, "Acceleration steers, rotates the wheels, and plays rolling tires")
	_check(car.audio.engine.pitch_scale > idle_pitch + 0.16, "Engine sound responds to throttle and speed")
	session.leave()
	_check(session.occupant != null, "Exit is blocked while the sedan is moving")
	car.set_drive(0.0, 0.0, true)
	await _frames(85)
	_check(car.is_stopped() and car.visuals._mats[&"brake"].emission_energy_multiplier > 3.0, "Handbrake stops the car and lights the brake lamps")
	car.set_drive(-1.0, 0.0)
	await _frames(85)
	_check(car.forward_speed() < -1.3 and car.reversing and car.visuals._mats[&"reverse"].emission_energy_multiplier > 3.0, "Reverse drives backward and lights the reversing lamps")
	car.set_drive(0.0, 0.0, true)
	await _frames(85)
	session.set_physics_process(true)


func _check_blocked_exit(level: Node3D, session: StreetCarSession, car: StreetCar) -> void:
	var blockers: Array[StaticBody3D] = []
	for side: float in [1.0, -1.0]:
		var blocker := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var volume := BoxShape3D.new()
		volume.size = Vector3(0.7, 2.0, 1.7)
		collider.shape = volume
		blocker.add_child(collider)
		level.add_child(blocker)
		blocker.global_transform = car.global_transform.translated_local(Vector3(side * 1.74, 1.1, 0.22))
		blockers.append(blocker)
	await _frames(3)
	session.leave()
	_check(session.occupant != null and session._notice == "No room to get out here", "Blocked doors keep the player safely in the car")
	for blocker: StaticBody3D in blockers:
		blocker.queue_free()
	await _frames(3)


func _place_exit_curb(level: Node3D, car: StreetCar) -> StaticBody3D:
	var marker := car.visuals.model.get_node("Exit_FL") as Node3D
	var outward := car.global_basis.x.slide(Vector3.UP).normalized()
	var point := marker.global_position + outward * 0.13
	var space := car.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.DOWN, 1, [car.get_rid()])
	var ground := space.intersect_ray(ray)
	var curb := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var volume := BoxShape3D.new()
	volume.size = Vector3(0.34, 0.26, 1.6)
	collider.shape = volume
	curb.add_child(collider)
	level.add_child(curb)
	point.y = float(ground.get("position", point).y) + 0.13
	curb.global_transform = Transform3D(Basis.looking_at(-car.global_basis.z.slide(Vector3.UP)), point)
	return curb


func _check_walk_away(actor: CharacterBody3D, car: StreetCar) -> void:
	var start := actor.global_position
	var outward := car.global_basis.x.slide(Vector3.UP).normalized()
	var local_direction := actor.global_basis.inverse() * outward
	var step := Vector2(local_direction.x, local_direction.z)
	actor.set_physics_process(false)
	for frame: int in 25:
		await physics_frame
		actor.set_server_input(step, false, false, actor._look_yaw, actor._look_pitch)
		actor._simulate_server_movement(1.0 / 60.0)
	actor.set_physics_process(true)
	_check((actor.global_position - start).dot(outward) > 0.8 and actor.is_on_floor(),
		"The player can walk away from the curb-side exit without getting stuck")


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
