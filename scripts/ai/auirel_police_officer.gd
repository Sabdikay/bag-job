class_name AuirelPoliceOfficer
extends CharacterBody3D
## A car crew member who uses the district walking grid once on foot.

const PERSONA := preload("res://scenes/characters/police_persona.tscn")
const DOORS: Array[String] = ["FL", "FR", "RL", "RR"]
const SEATS: Array[String] = ["Driver", "Passenger", "RearL", "RearR"]
const STEP_HEIGHT := 0.18

var officer_model: PackedScene
var seat_offset: float
var officer_height: float
var navigation: AuirelCrowdNavigation
var persona: PolicePersona
var car: StreetCar
var assigned_vehicle: StreetCar
var seat_index := -1
var transitioning := false
var destination := Vector3.INF
var _capsule: CapsuleShape3D
var _driver_pose: StreetCarDriverPose
var _route := PackedVector3Array()
var _step := 0
var _pace := 1.25
var _travel := &"Walk"
var _arrival := &"Idle"
var _face := Vector3.BACK
var _target: CharacterBody3D
var _contact := Vector3.INF
var _action_time := 0.0
var _repath := 0.0
var _blocked_time := 0.0
var _blocked_steps := PackedVector3Array()
var _blocked_near := Vector3.INF
var _step_landing := KinematicCollision3D.new()
var _squadmates: Array[AuirelPoliceOfficer] = []
var _drawn := false
var _fired := false


func _ready() -> void:
	floor_snap_length = 0.3
	collision_mask = 13
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.27
	_capsule.height = officer_height - 0.08
	var collider := CollisionShape3D.new()
	collider.shape = _capsule
	collider.position.y = _capsule.height * 0.5
	add_child(collider)
	persona = PERSONA.instantiate() as PolicePersona
	persona.add_child(officer_model.instantiate())
	add_child(persona)
	persona.configure_weapon(self, _clear_shot)
	persona.died.connect(_on_death)
	navigation.ignored.append(get_rid())


func available() -> bool:
	return not persona.is_dead() and not persona.is_knocked_out()


func set_squadmates(officers: Array[AuirelPoliceOfficer]) -> void:
	for other: AuirelPoliceOfficer in officers:
		if other == self:
			continue
		_squadmates.append(other)
		# Avoid doorway deadlocks between the two units. Steering still gives
		# squadmates room, and their capsules still block players and cars.
		add_collision_exception_with(other)


func place_in_car(vehicle: StreetCar, slot: int) -> void:
	car = vehicle
	assigned_vehicle = vehicle
	seat_index = slot
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	var seat := car.visuals.model.get_node("Seat_" + SEATS[slot]) as Node3D
	reparent(seat, false)
	position = Vector3(0, 0, seat_offset)
	rotation = Vector3.ZERO
	persona.play_duty(&"Sit")
	if slot == 0:
		car.driver = self
		_driver_pose = StreetCarDriverPose.new()
		_driver_pose.visuals = vehicle.visuals
		_driver_pose.procedural_seat = false
		persona.skeleton.add_child(_driver_pose)


func exit_spot(vehicle: StreetCar, slot: int) -> Vector3:
	var mount := vehicle.visuals.model.get_node("Exit_" + DOORS[slot]) as Node3D
	var side := 1.0 if DOORS[slot].ends_with("L") else -1.0
	if not vehicle.door_has_clearance(DOORS[slot]):
		return Vector3.INF
	var exclusions: Array[RID] = [get_rid(), vehicle.get_rid()]
	var space := get_world_3d().direct_space_state
	for offset: float in [0.0, 0.22, 0.44]:
		var point := mount.global_position + vehicle.global_basis.x * side * offset
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			point + Vector3.UP * 0.48, point - Vector3.UP * 0.55, 1, exclusions))
		if ground.is_empty():
			continue
		point.y = ground.position.y + 0.015
		var fit := PhysicsShapeQueryParameters3D.new()
		fit.shape = _capsule
		fit.transform.origin = point + Vector3.UP * (_capsule.height * 0.5 + 0.025)
		fit.collision_mask = 13
		fit.exclude = exclusions
		if space.intersect_shape(fit, 1).is_empty():
			return point
	return Vector3.INF


func leave_car(parent_node: Node3D, point: Vector3, exit_door: int = -1) -> void:
	if transitioning or seat_index < 0 or not available():
		return
	transitioning = true
	var vehicle := car
	var door := DOORS[exit_door if exit_door >= 0 else seat_index]
	vehicle.toggle_door(door, true, self)
	if _driver_pose != null:
		_driver_pose.queue_free()
		_driver_pose = null
		vehicle.driver = null
	await get_tree().create_timer(0.32, false).timeout
	if not available():
		vehicle.toggle_door(door, false)
		transitioning = false
		return
	persona.play_duty(&"StandUp")
	reparent(parent_node, true)
	var out := point + Vector3.UP * 0.04
	var elapsed := minf(0.65, persona.duration(&"StandUp"))
	var slide := create_tween()
	slide.tween_property(self, "global_position", out, elapsed).set_trans(Tween.TRANS_SINE)
	await slide.finished
	seat_index = -1
	car = null
	transitioning = false
	if available():
		collision_layer = 1
		collision_mask = 13
		set_physics_process(true)
		persona.play_duty(&"Idle")
	vehicle.toggle_door(door, false)


func board(vehicle: StreetCar, slot: int) -> void:
	if transitioning or seat_index >= 0 or not available() or vehicle.player_claimed:
		return
	transitioning = true
	var door := DOORS[slot]
	vehicle.toggle_door(door, true, self)
	if not vehicle.visuals.is_door_open(door):
		transitioning = false
		return
	vehicle.boarding_crew += 1
	_route.clear()
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	var seat := vehicle.visuals.model.get_node("Seat_" + SEATS[slot]) as Node3D
	await get_tree().create_timer(0.28, false).timeout
	if available():
		persona.play_duty(&"SitDown")
		var pose := seat.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, seat_offset))
		var slide := create_tween()
		slide.tween_property(self, "global_transform", pose, minf(0.65, persona.duration(&"SitDown")))
		await slide.finished
		if available():
			place_in_car(vehicle, slot)
	vehicle.toggle_door(door, false)
	vehicle.boarding_crew -= 1
	transitioning = false


func move_to(point: Vector3, clip: StringName, speed: float, arrival: StringName = &"Idle",
		occupants := PackedVector3Array()) -> void:
	if not destination.is_equal_approx(point) or global_position.distance_squared_to(_blocked_near) > 1.0:
		_blocked_steps.clear()
	destination = point
	_travel = clip
	_arrival = arrival
	_pace = speed
	if is_instance_valid(assigned_vehicle):
		for across: float in [-0.53, 0.0, 0.53]:
			for along: float in [-2.0, -1.0, 0.0, 1.0, 2.0]:
				occupants.append(assigned_vehicle.to_global(Vector3(across, 0.0, along)))
	_route = navigation.path(global_position, point, false, occupants, _blocked_steps)
	if _route.is_empty() and not _blocked_steps.is_empty():
		_blocked_steps.clear()
		_route = navigation.path(global_position, point, false, occupants)
	_step = 0
	persona.play_duty(clip if not _route.is_empty() else arrival)


func moving() -> bool:
	return _step < _route.size()


func watch(point: Vector3, clip: StringName) -> void:
	_route.clear()
	_face = point - global_position
	persona.play_duty(clip)


func respond(point: Vector3, suspect: CharacterBody3D) -> void:
	_contact = point
	_target = suspect
	_repath = 0.0
	if not _drawn:
		_action_time = persona.duration(&"DrawPistol") * 0.9
		watch(point, &"DrawPistol")
		_drawn = true


func stand_down() -> void:
	_contact = Vector3.INF
	_target = null
	_route.clear()
	if _drawn:
		_action_time = persona.duration(&"HolsterPistol") * 0.9
		persona.play_duty(&"HolsterPistol")
		_drawn = false


func hand_action_busy() -> bool:
	return _action_time > 0.0


func _physics_process(delta: float) -> void:
	if not available() or transitioning:
		return
	if persona.is_flash_blind():
		persona._animation_player.pause()
		return
	_action_time = maxf(0, _action_time - delta)
	_repath = maxf(0, _repath - delta)
	if _contact.is_finite():
		if persona.duty_clip == &"Shoot" and not persona._animation_player.is_playing():
			persona.play_duty(&"Aim")
		_update_response()
	velocity.x = 0.0
	velocity.z = 0.0
	var was_moving := moving()
	while moving() and Vector2(_route[_step].x - global_position.x, _route[_step].z - global_position.z).length_squared() < 0.0324:
		_step += 1
	if moving():
		var direction := _route[_step] - global_position
		direction.y = 0.0
		_face = direction
		var stride := _spaced_heading(direction.normalized()) * _pace
		velocity.x = stride.x
		velocity.z = stride.z
	elif was_moving:
		persona.play_duty(_arrival)
	if not is_on_floor():
		velocity += get_gravity() * delta
	var before := global_position
	move_and_slide()
	if moving() and global_position.distance_squared_to(before) < 0.000009:
		_blocked_time += delta
		if _blocked_time > 0.45:
			if _step_over_threshold():
				_blocked_time = 0.0
			else:
				_reroute_around_collision()
	else:
		_blocked_time = 0.0
	if Vector2(_face.x, _face.z).length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(_face.x, _face.z), minf(delta * 8.0, 1.0))


func _step_over_threshold() -> bool:
	if not is_on_floor() or _face.is_zero_approx():
		return false
	var rise := Vector3.UP * STEP_HEIGHT
	var advance := _face.normalized() * 0.19
	var raised := global_transform.translated(rise)
	if test_move(global_transform, rise) or test_move(raised, advance):
		return false
	var over_step := raised.translated(advance)
	if not test_move(over_step, -rise, _step_landing) or _step_landing.get_normal().y < 0.7:
		return false
	var height := STEP_HEIGHT + _step_landing.get_travel().y
	if height < 0.012:
		return false
	global_position = over_step.origin + _step_landing.get_travel()
	apply_floor_snap()
	return true


func _spaced_heading(heading: Vector3) -> Vector3:
	if global_position.distance_squared_to(destination) < 0.65:
		return heading
	var across := Vector3(heading.z, 0.0, -heading.x)
	var spacing := 0.0
	for other: AuirelPoliceOfficer in _squadmates:
		if not is_instance_valid(other) or other.collision_layer == 0:
			continue
		var away := (global_position - other.global_position).slide(Vector3.UP)
		var distance := away.length()
		if distance > 0.02 and distance < 0.7:
			spacing += across.dot(away / distance) * (0.7 - distance)
	return (heading + across * clampf(spacing, -0.22, 0.22)).normalized()


func _reroute_around_collision() -> void:
	_blocked_time = 0.0
	if global_position.distance_squared_to(_blocked_near) > 1.0:
		_blocked_steps.clear()
		_blocked_near = global_position
		navigation.refresh_near(global_position)
	var occupants := PackedVector3Array()
	for index: int in get_slide_collision_count():
		var collision := get_slide_collision(index)
		var blocker := collision.get_collider() as Node3D
		if blocker is CharacterBody3D or blocker is StreetCar:
			occupants.append(blocker.global_position)
		elif absf(collision.get_normal().y) < 0.65 and not _blocked_steps.has(_route[_step]):
			# The real capsule can catch an edge between two sampled cells.
			# Exclude that waypoint for this officer's replan only.
			if _blocked_steps.size() == 3:
				_blocked_steps.remove_at(0)
			_blocked_steps.append(_route[_step])
	move_to(destination, _travel, _pace, _arrival, occupants)


func _update_response() -> void:
	if _action_time > 0 or persona.gun.revolver.is_reloading():
		return
	var sees_suspect: bool = is_instance_valid(_target) and not _target._is_dead and _visible_from(global_position + Vector3.UP * 1.48)
	if sees_suspect:
		_contact = _target.global_position
		var aim_point := _aim_point()
		persona.aim_direction = persona.gun.revolver.get_aim_transform().origin.direction_to(aim_point)
		var distance := global_position.distance_to(_contact)
		if distance <= 13.5:
			_engage()
			return
	if _repath > 0.0:
		return
	_repath = 0.85
	var goal := _contact
	var doors := get_tree().current_scene.get_node_or_null("FrontDoors") as AuirelRearDoors
	if doors != null and global_position.z > doors.global_position.z and goal.z < doors.global_position.z - 0.8:
		if doors.open_fraction < 0.9:
			if not doors.target_open:
				doors.request_toggle(self)
			goal = doors.global_position + Vector3(0, 0, 2.1)
		else:
			navigation.refresh_near(doors.global_position)
	if global_position.distance_to(goal) < 0.85:
		watch(_contact, &"CoverCrouch" if _fired else &"CoverAim")
	elif sees_suspect and global_position.distance_to(goal) < 17.0:
		move_to(goal, &"AimWalk", 1.2, &"CoverAim")
	else:
		move_to(goal, &"ArmedRun", 3.4, &"CoverCrouch")


func _engage() -> void:
	if persona.gun.revolver.ammo == 0:
		watch(_contact, &"Reload")
		persona.gun.reload()
		return
	if not persona.duty_clip in [&"Aim", &"AimShout", &"CoverAim", &"Shoot"]:
		if moving() and persona.duty_clip == &"AimWalk" and _repath > 0.0:
			return
		watch(_contact, &"AimShout" if not _fired else &"Aim")
		_action_time = 0.55
		return
	var muzzle := persona.gun.revolver.get_aim_transform()
	if persona.gun.revolver.is_busy():
		return
	if _clear_shot(muzzle).is_zero_approx():
		if _repath <= 0.0:
			_find_firing_angle()
		return
	watch(_contact, &"Shoot")
	_fired = true
	_action_time = 1.45 + float(get_index() % 3) * 0.21


func _find_firing_angle() -> void:
	_repath = 0.9
	var across := global_basis.x * (-1.0 if get_index() % 2 == 0 else 1.0)
	# A clear view at head height can still leave the muzzle behind a counter
	# or another responder. Try a short step to either side before firing.
	for offset: float in [1.2, -1.2, 2.0, -2.0]:
		var candidate := navigation.nearest(global_position + across * offset)
		if not candidate.is_finite() or candidate.distance_to(global_position) < 0.5:
			continue
		if _visible_from(candidate + Vector3.UP * 1.22) and navigation.segment_clear(global_position, candidate):
			move_to(candidate, &"AimWalk", 1.45, &"CoverAim")
			return
	watch(_contact, &"CoverAim")


func _aim_point() -> Vector3:
	return _target.global_position + Vector3.UP * (0.76 if _target.is_crouching else 1.10)


func _visible_from(origin: Vector3) -> bool:
	var point := _aim_point()
	if origin.distance_to(point) > 19.0 or GrenadeBurst.blocks_sight(self, origin, point):
		return false
	var query := PhysicsRayQueryParameters3D.create(origin, point, 1 | CarryableLoot.PHYSICS_LAYER, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == _target


func _clear_shot(muzzle: Transform3D) -> Vector3:
	if not _contact.is_finite() or not available() or persona.is_flash_blind():
		return Vector3.ZERO
	if not is_instance_valid(_target) or _target._is_dead or not _visible_from(muzzle.origin):
		return Vector3.ZERO
	var aim := muzzle.origin.direction_to(_aim_point())
	return aim if aim.dot(-muzzle.basis.z.normalized()) >= 0.78 else Vector3.ZERO


func apply_weapon_damage(damage: float, part: String) -> void:
	persona.apply_weapon_damage(damage, part)


func apply_fatal_blast() -> void:
	persona.apply_fatal_blast()


func apply_vehicle_impact(damage: float, launch: Vector3, source: StreetCar = null) -> void:
	persona.apply_vehicle_impact(damage, launch, source)


func _on_death() -> void:
	if is_instance_valid(car) and seat_index >= 0:
		persona.keep_ragdoll_in_cabin(car)
		if car.driver == self:
			car.driver = null
			car.stop_engine()
		if is_instance_valid(_driver_pose):
			_driver_pose.active = false
			_driver_pose.queue_free()
			_driver_pose = null
		var unit := car.get_parent()
		if is_inside_tree() and get_parent() != unit:
			reparent(unit, true)
		seat_index = -1
		car = null
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
