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
	player.maximum_health = 500.0
	player._health = player.maximum_health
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
	var guard := population.actors[&"security"] as AuirelAmbientActor
	_check(guard.current_action == &"RadioTalk" and guard._speech.text.contains("Dispatch")
		and guard._speech.text.contains("inside" if inside else "outside"),
		"A real player shot prompts the security guard's radio report")
	var emergency_on_route := false
	for frame: int in 90:
		await physics_frame
		var responding := dispatch.assignment
		if is_instance_valid(responding) and responding.state == AuirelPoliceUnit.State.DRIVE_TO_CALL:
			emergency_on_route = emergency_on_route or (responding.emergency.lights_on
				and responding.emergency.siren.playing and responding.emergency.siren.bus == &"SFX")
	var assigned := dispatch.assignment
	_check(is_instance_valid(assigned) and dispatch.calls_sent == 1 and emergency_on_route,
		"One patrol answers with an audible spatial siren and flashing lightbar")
	if not is_instance_valid(assigned):
		quit(1)
		return
	var shots := [0]
	var sound := [false]
	var smoke := [false]
	for officer: AuirelPoliceOfficer in assigned.crew:
		var sidearm := officer.persona.gun
		sidearm.shot_fired.connect(func(_point: Vector3) -> void:
			shots[0] += 1
			sound[0] = sound[0] or sidearm.shot_audio.playing
			smoke[0] = smoke[0] or sidearm.muzzle_smoke.emitting
		)
	for frame: int in 2200:
		await physics_frame
		if assigned.arrival_count > 0 and shots[0] > 0:
			break
	_check(assigned.arrival_count == 1 and not assigned.emergency.siren.playing and assigned.emergency.lights_on,
		"The unit reaches the call and keeps its beacons on after stopping the siren")
	_check(assigned.crew.filter(func(officer: AuirelPoliceOfficer) -> bool: return officer.seat_index < 0).size() >= 2,
		"The crew disembarks with collision enabled on foot")
	_check(shots[0] > 0 and sound[0] and smoke[0] and player._health < player.maximum_health,
		"An officer fires with shared sound, muzzle smoke and player damage")
	player.global_position = Vector3(-29.0, 0.17, 13.0)
	for frame: int in 4600:
		await physics_frame
		if assigned.state == AuirelPoliceUnit.State.PATROL:
			break
	_check(assigned.state == AuirelPoliceUnit.State.PATROL and not assigned.emergency.lights_on
		and assigned.crew.all(func(officer: AuirelPoliceOfficer) -> bool: return officer.car == assigned.car),
		"After the scene clears, the crew boards and the cruiser resumes patrol")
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
