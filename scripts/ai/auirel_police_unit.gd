class_name AuirelPoliceUnit
extends Node3D
## One cruiser and its crew. Street and incident travel share the map's lane.

enum State { PATROL, DRIVE_TO_CALL, DRIVE_TO_BREAK, EXITING, ON_SCENE, BREAK, BOARDING, ON_FOOT }

const CAR := preload("res://scenes/vehicles/street_car.tscn")
const Traffic := preload("res://scripts/vehicles/street_car_traffic.gd")
const DUTIES: Array[StringName] = [
	&"LookAround", &"Radio", &"WriteTicket", &"Talk", &"WaveOn", &"Stop", &"Point", &"Coffee",
]

var lane: Path3D
var navigation: AuirelCrowdNavigation
var car: StreetCar
var emergency: PoliceEmergency
var following_unit: AuirelPoliceUnit
var crew: Array[AuirelPoliceOfficer] = []
var state := State.PATROL
var progress := 0.0
var target_progress := 0.0
var arrival_count := 0
var _patrol_time := 0.0
var _clock := 0.0
var _radio_timer := 0.0
var _break_index := 0
var _incident := Vector3.INF
var _suspect: CharacterBody3D
var _seat_spots: Dictionary[AuirelPoliceOfficer, Vector3] = {}
var _obstacle := KinematicCollision3D.new()


func setup(model: PackedScene, suv: bool, roster: Array, offset: float) -> void:
	car = CAR.instantiate() as StreetCar
	car.name = "PoliceSUV" if suv else "PoliceSedan"
	car.registration = "AU 902" if suv else "AU 901"
	car.paint_index = -1
	car.wheel_radius = 0.38 if suv else 0.36
	car.wheelbase = 3.06 if suv else 2.89
	car.driving_bounds = Rect2(-72, -47, 145, 86.5)
	var visuals := car.get_node("Visuals") as StreetCarVisuals
	visuals.replacement_model = model
	_resize_shape(car.get_node("LowerBody"), Vector3(1.96, 0.80, 4.90) if suv else Vector3(1.88, 0.78, 4.80),
		Vector3(0, 0.83 if suv else 0.67, 0))
	_resize_shape(car.get_node("Cabin"), Vector3(1.76, 0.76, 2.6) if suv else Vector3(1.62, 0.72, 2.30),
		Vector3(0, 1.60 if suv else 1.47, -0.32))
	add_child(car)
	car.claimed_by_player.connect(_lose_vehicle)
	var point := Traffic.lane_point(lane, offset)
	var heading := point.direction_to(Traffic.lane_point(lane, offset + 1.0))
	car.place_on_road(Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.z)), point + Vector3.UP * 0.04))
	progress = offset
	emergency = PoliceEmergency.new()
	emergency.name = "Emergency"
	car.add_child(emergency)
	emergency.setup(car)
	for slot: int in roster.size():
		var entry: Array = roster[slot]
		var officer := AuirelPoliceOfficer.new()
		officer.name = entry[0]
		officer.officer_model = entry[1]
		officer.officer_height = entry[2]
		officer.seat_offset = entry[3]
		officer.navigation = navigation
		add_child(officer)
		crew.append(officer)
		officer.place_in_car(car, slot)
	car.start_engine()
	_patrol_time = 42.0
	_radio_timer = 3.0 if suv else 7.0


func _resize_shape(node: CollisionShape3D, size: Vector3, center: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	node.shape = box
	node.position = center


func can_dispatch() -> bool:
	return state in [State.PATROL, State.DRIVE_TO_BREAK] and not car.player_claimed and car.damage.health > 0.0 \
		and is_instance_valid(car.driver) and car.driver.available()


func _lose_vehicle() -> void:
	emergency.set_response(false)
	if state in [State.BREAK, State.BOARDING, State.EXITING]:
		state = State.ON_FOOT


func can_answer_on_foot() -> bool:
	return state == State.ON_FOOT and crew.any(func(officer: AuirelPoliceOfficer) -> bool: return officer.available())


func respond_on_foot(point: Vector3, suspect: CharacterBody3D) -> void:
	_incident = point
	_suspect = suspect
	_clock = 0.0
	for officer: AuirelPoliceOfficer in crew:
		if officer.available() and officer.seat_index < 0 and not officer.transitioning:
			officer.respond(point, suspect)


func is_responding() -> bool:
	return _incident.is_finite()


func recall_from_break() -> void:
	if state == State.BREAK:
		_head_back()


func plan_stop(point: Vector3, reserved := PackedFloat32Array()) -> Vector2:
	var length := lane.curve.get_baked_length()
	var best := Vector2(0.0, INF)
	for distance: int in range(3, int(length), 3):
		var candidate := fposmod(progress + float(distance), length)
		var road := Traffic.lane_point(lane, candidate)
		if not navigation.nearest(road).is_finite() or _reserved_has_stop(road, reserved):
			continue
		var score := road.distance_to(point) + float(distance) * 0.32
		if score < best.y:
			best = Vector2(candidate, score)
	return best


func plan_followup_stop(lead_stop: float, point: Vector3) -> Vector2:
	var length := lane.curve.get_baked_length()
	var lead_heading := Traffic.lane_point(lane, lead_stop - 1.0).direction_to(Traffic.lane_point(lane, lead_stop + 1.0))
	for gap: float in [8.0, 10.0, 12.0]:
		var candidate := fposmod(lead_stop - gap, length)
		var road := Traffic.lane_point(lane, candidate)
		var heading := road.direction_to(Traffic.lane_point(lane, candidate + 1.0))
		if heading.dot(lead_heading) > 0.8 and navigation.nearest(road).is_finite():
			return Vector2(candidate, road.distance_to(point))
	return plan_stop(point, PackedFloat32Array([lead_stop]))


func _reserved_has_stop(road: Vector3, reserved: PackedFloat32Array) -> bool:
	for stop: float in reserved:
		if road.distance_squared_to(Traffic.lane_point(lane, stop)) < 144.0:
			return true
	return false


func answer_call(point: Vector3, suspect: CharacterBody3D, stop: float) -> void:
	_incident = point
	_suspect = suspect
	target_progress = stop
	state = State.DRIVE_TO_CALL
	_clock = 0.0
	emergency.set_response(true)
	crew[1].persona.play_duty(&"SitRadio")


func report_update(point: Vector3, suspect: CharacterBody3D) -> void:
	_incident = point
	_suspect = suspect
	if state in [State.ON_SCENE, State.ON_FOOT]:
		_clock = 0.0
		for officer: AuirelPoliceOfficer in crew:
			if officer.available() and officer.seat_index < 0:
				officer.respond(point, suspect)


func _physics_process(delta: float) -> void:
	if car == null:
		return
	progress = lane.curve.get_closest_offset(lane.to_local(car.global_position))
	_clock += delta
	match state:
		State.PATROL:
			_patrol(delta)
		State.DRIVE_TO_CALL, State.DRIVE_TO_BREAK:
			_approach()
		State.EXITING:
			_exit_step()
		State.ON_SCENE:
			if _clock > 32.0 or (is_instance_valid(_suspect) and _suspect._is_dead and _clock > 6.0):
				_head_back()
		State.BREAK:
			if _clock > 15.0:
				_head_back()
			elif _clock > 6.0 and _break_index % 2 == 0:
				_break_index += 1
				_assign_break_duties()
		State.BOARDING:
			_board_step()
		State.ON_FOOT:
			if not car.player_claimed and car.is_stopped() and car.has_seated_crew() and _clock > 1.0:
				_deploy_disabled_crew()
			if _incident.is_finite() and (_clock > 32.0 or not is_instance_valid(_suspect) or _suspect._is_dead):
				_head_back()


func _patrol(delta: float) -> void:
	if not can_dispatch():
		if not car.player_claimed and car.is_stopped():
			_deploy_disabled_crew()
		return
	Traffic.drive_lane(car, lane, progress, _convoy_pace(7.0), _obstacle)
	_patrol_time -= delta
	_radio_timer -= delta
	if _radio_timer <= 0:
		var passenger := crew[1].persona
		passenger.play_duty(&"Sit" if passenger.duty_clip == &"SitRadio" else &"SitRadio")
		_radio_timer = 12.0 if passenger.duty_clip == &"Sit" else 4.0
	if _patrol_time <= 0.0:
		target_progress = plan_stop(car.global_position + car.global_basis.z * 14.0).x
		state = State.DRIVE_TO_BREAK
		_clock = 0.0


func _approach() -> void:
	if not is_instance_valid(car.driver) or car.damage.health <= 0.0:
		if car.is_stopped():
			_deploy_disabled_crew()
		return
	var length := lane.curve.get_baked_length()
	var remaining := wrapf(target_progress - progress, -2.5, length - 2.5)
	var responding := state == State.DRIVE_TO_CALL
	Traffic.drive_lane(car, lane, progress, _convoy_pace(11.3) if responding else 6.0, _obstacle, remaining)
	var stopped_early := _clock > 6.0 and car.is_stopped() and remaining < 8.0
	if responding and _clock > 6.0 and car.is_stopped() and remaining < 22.0:
		# Park behind a stopped vehicle if it occupies the approach to our stop.
		if car.test_move(car.global_transform, car.global_basis.z * 2.2, _obstacle, 0.02):
			var blocker := _obstacle.get_collider() as StreetCar
			stopped_early = stopped_early or (blocker != null and blocker.is_stopped())
	if remaining > 2.2 and not stopped_early:
		return
	car.set_drive(0, 0, true)
	if not car.is_stopped():
		return
	_seat_spots.clear()
	var unavailable_exit := false
	for officer: AuirelPoliceOfficer in crew:
		if not officer.available() or officer.seat_index < 0:
			continue
		var point := officer.exit_spot(car, officer.seat_index)
		if point.is_finite():
			_seat_spots[officer] = point
		else:
			unavailable_exit = true
	if _seat_spots.is_empty() or (responding and unavailable_exit):
		target_progress = fposmod(progress + 5.0, length)
		_clock = 0.0
		if responding:
			emergency.warn_clearance()
		return
	emergency.set_response(false, responding)
	state = State.EXITING
	_clock = 0.0
	for officer: AuirelPoliceOfficer in _seat_spots:
		officer.leave_car(self, _seat_spots[officer])


func _convoy_pace(preferred: float) -> float:
	if not is_instance_valid(following_unit) or following_unit.state != state:
		return preferred
	var follower := following_unit.car
	if not is_instance_valid(follower) or follower.player_claimed or not follower.powered:
		return preferred
	var length := lane.curve.get_baked_length()
	var gap := fposmod(progress - following_unit.progress, length)
	if gap < 9.0 or gap > length * 0.5:
		return preferred
	# Pace the lead car through a turn so the longer SUV can follow it out.
	return clampf(follower.forward_speed() + (12.0 - gap) * 1.6, 1.35, preferred)


func _deploy_disabled_crew() -> void:
	car.set_drive(0, 0, true)
	emergency.set_response(false)
	_seat_spots.clear()
	var used_doors: Array[int] = []
	for officer: AuirelPoliceOfficer in crew:
		if not officer.available() or officer.seat_index < 0:
			continue
		for door: int in [officer.seat_index, officer.seat_index ^ 1]:
			if door in used_doors:
				continue
			var point := officer.exit_spot(car, door)
			if point.is_finite():
				used_doors.append(door)
				_seat_spots[officer] = point
				officer.leave_car(self, point, door)
				break
	if _seat_spots.is_empty():
		state = State.ON_FOOT
		_clock = 0.0
	else:
		state = State.EXITING


func _exit_step() -> void:
	for officer: AuirelPoliceOfficer in _seat_spots:
		if officer.transitioning:
			return
	_clock = 0.0
	if _incident.is_finite():
		state = State.ON_SCENE
		arrival_count += 1
		for officer: AuirelPoliceOfficer in _seat_spots:
			if officer.available() and officer.seat_index < 0:
				officer.respond(_incident, _suspect)
	elif car.damage.health <= 0.0 or not crew[0].available():
		state = State.ON_FOOT
	else:
		state = State.BREAK
		_break_index += 2 - (_break_index % 2)
		_assign_break_duties()


func _assign_break_duties() -> void:
	for officer: AuirelPoliceOfficer in _seat_spots:
		if not officer.available() or officer.seat_index >= 0:
			continue
		var slot := crew.find(officer)
		var clip := DUTIES[(_break_index + slot * 3) % DUTIES.size()]
		var side := 1.0 if slot != 1 else -1.0
		var spot := _seat_spots[officer] + car.global_basis.x * side * (1.9 + slot * 0.2)
		spot += car.global_basis.z * (1.6 - slot * 1.4)
		if _clock > 6.0:
			officer.watch(car.global_position, clip)
		else:
			officer.move_to(spot, &"CoffeeWalk" if clip == &"Coffee" else &"Walk", 1.16, clip)


func _head_back() -> void:
	state = State.ON_FOOT if car.player_claimed or car.damage.health <= 0.0 or not crew[0].available() else State.BOARDING
	_incident = Vector3.INF
	_suspect = null
	_clock = 0.0
	for officer: AuirelPoliceOfficer in crew:
		if officer.available() and officer.seat_index < 0:
			officer.stand_down()


func _board_step() -> void:
	var anyone_out := false
	for slot: int in crew.size():
		var officer := crew[slot]
		if not officer.available() or officer.seat_index >= 0:
			continue
		anyone_out = true
		if officer.transitioning or officer.hand_action_busy():
			continue
		var exit: Vector3 = _seat_spots.get(officer, Vector3.INF)
		if not exit.is_finite():
			continue
		if officer.global_position.distance_to(exit) < 0.5:
			officer.board(car, slot)
		elif not officer.moving() or not officer.destination.is_equal_approx(exit):
			officer.move_to(exit, &"Walk", 1.5)
	if not anyone_out and not car.visuals.doors_in_motion_or_open():
		emergency.set_response(false)
		state = State.PATROL
		_patrol_time = 48.0 + randf_range(0.0, 15.0)
