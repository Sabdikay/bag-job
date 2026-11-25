extends SceneTree
## Run with Godot 4.7.2, --headless and --fixed-fps 60.

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	var world := current_scene
	var population := world.get_node("Population")
	var dispatch := world.get_node("PoliceDispatch") as AuirelPoliceDispatch
	var player := world.get_node("TestPlayer") as CharacterBody3D
	var inside := "--inside" in OS.get_cmdline_user_args()
	player.set_physics_process(false)
	player.set_process(false)
	player.maximum_health = 2000.0
	player._health = player.maximum_health
	# Keep the stationary target alive through the later-arriving cruiser.
	player.health_changed.connect(func(_hp: float, _maximum: float) -> void: player._injuries.stop_bleeding())
	player.global_position = Vector3(-3.8, 0.17, -10.0 if inside else -4.7)
	if not population.ready_to_live:
		await population.population_ready
	await physics_frame
	_check(dispatch.units.size() == 2, "Both imported cruisers start on the active road loop")
	if dispatch.units.size() != 2:
		quit(1)
		return
	var bouncer := population.actors[&"bouncer"] as AuirelAmbientActor
	_check(bouncer.global_position.z > world.get_node("FrontDoors").global_position.z
		and bouncer.global_position.distance_to(Vector3(-1.5, 0.17, -5.85)) < 0.65,
		"The main bouncer stands outside beside the entrance")
	var west_bouncer := population.actors[&"bouncer2"] as AuirelResponder
	_check(west_bouncer.global_position.z > world.get_node("FrontDoors").global_position.z
		and west_bouncer.global_position.distance_to(Vector3(-6.05, 0.17, -5.85)) < 0.65,
		"The second bouncer stands outside on the west side of the entrance")
	var imports_ok := true
	var starts: Array[Vector3] = []
	var officers := 0
	for unit: AuirelPoliceUnit in dispatch.units:
		starts.append(unit.car.global_position)
		for officer: AuirelPoliceOfficer in unit.crew:
			officers += 1
			imports_ok = imports_ok and officer.persona._animation_player.get_animation_list().size() >= 26
			imports_ok = imports_ok and officer.car == unit.car and officer.persona.duty_clip == &"Sit"
	_check(officers == 6 and imports_ok, "All six officers retain their imported clips and occupy actual seats")
	await _frames(130)
	for index: int in dispatch.units.size():
		_check(dispatch.units[index].car.global_position.distance_to(starts[index]) > 1.2,
			"Patrol vehicle %d drives instead of staying parked" % index)

	var weapon := preload("res://scenes/objects/pistol_weapon.tscn").instantiate() as PistolWeapon
	player.equip_pistol(weapon)
	await _frames(6)
	weapon.pull_trigger()
	weapon.release_trigger()
	await _frames(15)
	var guard := population.actors[&"security"] as AuirelResponder
	_check(guard.current_action == &"RadioTalk" and guard._speech.text.contains("Dispatch")
		and guard._speech.text.contains("inside" if inside else "outside"),
		"A real player shot prompts the security guard's radio report")
	var street_officer := population.actors[&"officer"] as AuirelResponder
	var on_foot_shots: Dictionary[StringName, int] = {&"officer": 0, &"security": 0}
	for responder: AuirelResponder in [street_officer, guard]:
		_check(responder.sidearm.pistol != null, "%s carries the shared Glock model" % responder.name)
		responder.sidearm.shot_fired.connect(func(_point: Vector3) -> void: on_foot_shots[responder.role] += 1)
	var crew_fire_effects: Dictionary = {}
	var emergency_on_route: Dictionary = {}
	var deployed: Dictionary = {}
	var close_approach := false
	var punched: Dictionary = {}
	var active_bouncers: Array[AuirelResponder] = [bouncer as AuirelResponder, west_bouncer]
	for actor: AuirelResponder in active_bouncers:
		actor.punch_landed.connect(func() -> void: punched[actor] = true)
	for unit: AuirelPoliceUnit in dispatch.units:
		for officer: AuirelPoliceOfficer in unit.crew:
			var sidearm := officer.persona.gun
			sidearm.shot_fired.connect(func(_point: Vector3) -> void:
				if sidearm.shot_audio.playing and sidearm.muzzle_smoke.emitting:
					crew_fire_effects[unit] = true)
	for frame: int in 4650:
		await physics_frame
		var lead := dispatch.units[0]
		var follow := dispatch.units[1]
		if lead.state == AuirelPoliceUnit.State.DRIVE_TO_CALL and follow.state == AuirelPoliceUnit.State.DRIVE_TO_CALL:
			var gap := lead.car.global_position.distance_to(follow.car.global_position)
			close_approach = close_approach or (gap > 4.9 and gap < 15.0
				and lead.car.global_basis.z.dot(follow.car.global_basis.z) > 0.88)
		for unit: AuirelPoliceUnit in dispatch.units:
			if unit.state == AuirelPoliceUnit.State.DRIVE_TO_CALL and unit.emergency.lights_on \
					and unit.emergency.siren.playing and unit.emergency.siren.bus == &"SFX":
				emergency_on_route[unit] = true
			if unit.state == AuirelPoliceUnit.State.ON_SCENE and unit.arrival_count == 1 and unit.emergency.lights_on \
					and not unit.emergency.siren.playing and unit.crew.all(
						func(officer: AuirelPoliceOfficer) -> bool: return officer.seat_index < 0 and officer.collision_layer == 1):
				deployed[unit] = true
		if deployed.size() == 2 and crew_fire_effects.size() == 2 and punched.size() == 2 \
				and on_foot_shots[&"officer"] > 0 and on_foot_shots[&"security"] > 0:
			break
	_check(dispatch.calls_sent == 1 and emergency_on_route.size() == 2,
		"One player shot sends both cruisers with spatial sirens and flashing lightbars")
	_check(close_approach, "Both cruisers respond close together in the same direction")
	for unit: AuirelPoliceUnit in dispatch.units:
		_check(deployed.has(unit), "%s unloads all three officers before pursuing on foot" % unit.name)
		_check(crew_fire_effects.has(unit), "%s officers engage with audible gunfire and muzzle smoke" % unit.name)
	_check(on_foot_shots[&"officer"] > 0, "The street officer joins the response and fires his Glock")
	_check(on_foot_shots[&"security"] > 0, "Store security draws and fires after radioing dispatch")
	_check(punched.size() == 2 and player._health < player.maximum_health,
		"Both bouncers close in and land a punch on the player")
	player.global_position = Vector3(-29.0, 0.17, 13.0)
	var back_on_patrol: Dictionary = {}
	for frame: int in 5000:
		await physics_frame
		for unit: AuirelPoliceUnit in dispatch.units:
			if unit.state == AuirelPoliceUnit.State.PATROL and not unit.emergency.lights_on and unit.crew.all(
					func(officer: AuirelPoliceOfficer) -> bool: return officer.car == unit.car):
				back_on_patrol[unit] = true
		if back_on_patrol.size() == 2:
			break
	for unit: AuirelPoliceUnit in dispatch.units:
		if back_on_patrol.has(unit):
			continue
		for officer: AuirelPoliceOfficer in unit.crew:
			if officer.car != unit.car:
				print("Still on foot: %s at %s, heading to %s" % [officer.name, officer.global_position, officer.destination])
	_check(back_on_patrol.size() == 2, "Both crews board and return to patrol after the scene clears")
	print("Auirel police smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(condition: bool, text: String) -> void:
	if condition:
		print("PASS: ", text)
	else:
		_failures += 1
		push_error("FAIL: " + text)
