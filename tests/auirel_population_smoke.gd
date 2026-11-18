extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/auirel_population_smoke.gd

var _failures: int = 0
var _population: Node3D
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(2861)
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	_population = current_scene.get_node("Population") as Node3D
	_player = current_scene.get_node("TestPlayer") as CharacterBody3D
	_player.set_physics_process(false)
	_player.set_process(false)
	for frame: int in 900:
		await physics_frame
		if _population.ready_to_live:
			break
	_check(_population.ready_to_live, "The physical navigation grid finishes building")
	if not _population.ready_to_live:
		quit(1)
		return
	_check(_population.actors.size() == 9, "All nine cast members spawn in Auirel")
	_check_authored_routines()
	await _check_daily_life()
	await _check_greeting()
	await _check_dealer()
	await _check_recovery()
	await _check_shots_and_death()
	print("Auirel population smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_authored_routines() -> void:
	for actor: AuirelAmbientActor in _population.actors.values():
		var all_reachable := true
		var all_animated := true
		for stop: Marker3D in actor.profile.get_children():
			var route := actor.navigation.path(actor.global_position, stop.global_position)
			all_reachable = all_reachable and not route.is_empty()
			if not route.is_empty():
				all_reachable = all_reachable and route[-1].distance_to(stop.global_position) < 0.9
			all_animated = all_animated and not actor.persona._resolve_animation(stop.action).is_empty()
			all_animated = all_animated and not actor.persona._resolve_animation(stop.travel_action).is_empty()
		_check(all_reachable, "%s has reachable, clear work and patrol stops" % actor.role)
		_check(all_animated, "%s uses real imported action and travel clips" % actor.role)
		_check(_clear_of_furniture(actor), "%s spawns outside walls and furniture" % actor.role)
	var boss := _actor(&"boss")
	var officer := _actor(&"officer")
	_check(boss.global_position.z < -14 and _actor(&"security").global_position.z < -14,
		"Boss and security guard start in the safe office")
	_check(_actor(&"bouncer").global_position.distance_to(Vector3(2.8, 0.144, -2.8)) < 0.5,
		"Bouncer starts beside the main entrance")
	_check(_actor(&"assistant").current_action == &"CheckoutTyping", "Assistant starts working the checkout")
	_check(boss.persona.has_node("MouthCigar") and officer.persona.find_child("CigarMouth", true, false) == null,
		"Only the boss smokes a cigar; the patrolling officer has none")


func _check_daily_life() -> void:
	var origins: Dictionary = {}
	var distances: Dictionary = {}
	var seen: Dictionary = {}
	var boss_visited := false
	var boss_returned := false
	var boss_conversed := false
	var clear := true
	var office_guard := true
	var entrance_bouncer := true
	for actor: AuirelAmbientActor in _population.actors.values():
		origins[actor.role] = actor.global_position
		distances[actor.role] = 0.0
		seen[actor.role] = []
	# Let real schedules and physical path following run, including both office
	# arches, crowded pavements, the curb ramp and staff conversation rendezvous.
	for frame: int in 9000:
		await physics_frame
		for actor: AuirelAmbientActor in _population.actors.values():
			distances[actor.role] = maxf(distances[actor.role], actor.global_position.distance_to(origins[actor.role]))
			if not seen[actor.role].has(actor.current_action):
				seen[actor.role].append(actor.current_action)
			if frame % 180 == 0:
				clear = clear and _clear_of_furniture(actor) and actor.global_position.y > -0.03
		var boss := _actor(&"boss")
		boss_visited = boss_visited or boss.global_position.z > -12.5
		boss_returned = boss_returned or (boss_visited and boss.global_position.z < -15.0)
		boss_conversed = boss_conversed or boss.mode == &"talk"
		office_guard = office_guard and _actor(&"security").global_position.z < -13.0
		entrance_bouncer = entrance_bouncer and _actor(&"bouncer").global_position.distance_to(origins[&"bouncer"]) < 2.0
	_check(clear, "Moving actors stay above ground and outside walls and furniture")
	_check(boss_visited and boss_returned, "Boss walks from the safe office into the showroom and back")
	_check(office_guard and distances[&"security"] > 4.0, "Security walks around the office and stays with the safe")
	_check(entrance_bouncer, "Bouncer remains on entrance duty")
	_check(distances[&"officer"] > 18, "Officer completes the street patrol")
	_check(distances[&"citizen"] > 15 and distances[&"citizen2"] > 15, "Both citizens walk the street rather than pacing in place")
	_check(distances[&"salesman"] > 7 and distances[&"assistant"] > 4, "Both sales staff walk between shop duties")
	_check(seen[&"salesman"].has(&"InspectLoupe") and seen[&"assistant"].has(&"CheckoutTyping"),
		"Salesman inspects jewelry and assistant returns to checkout work")
	_check(_population.conversation_count > 0 and boss_conversed, "Staff converse with each other and with the visiting boss")
	_check(seen[&"dealer"].has(&"Run") and seen[&"dealer"].has(&"PhoneCall"),
		"Dealer uses street routines and evades the live police patrol")
	var prop := _actor(&"boss").persona.get_node("MouthCigar")._prop as SmokingProp
	_check(prop.smoke.emitting, "Boss's mouth cigar emits smoke throughout his routines")


func _check_greeting() -> void:
	_population._social_clock = 10000.0
	for actor: AuirelAmbientActor in _population.actors.values():
		if actor.mode in [&"meet", &"wait_social", &"talk"]:
			actor.cancel_social()
	var salesman := _actor(&"salesman")
	var assistant := _actor(&"assistant")
	salesman._event_cooldown = 0
	assistant._event_cooldown = 0
	_player.position = Vector3(0, 0.17, -2.6)
	await _frames(2)
	var before := salesman.greeted_count
	_player.position = Vector3(0, 0.17, -5.8)
	await _frames(2)
	_check(salesman.greeted_count == before + 1 and assistant.mode == &"greet",
		"Entering the store triggers a greeting from both sales staff")
	for frame: int in 1200:
		await physics_frame
		if salesman.current_action == &"Greet":
			break
	_check(salesman.current_action == &"Greet" and salesman.global_position.z > -7.0,
		"Salesman physically approaches the entrance and plays his greeting")
	_player.position = Vector3(0, 0.17, -2.6)
	await _frames(2)
	_player.position = Vector3(0, 0.17, -5.8)
	await _frames(2)
	_check(salesman.greeted_count == before + 1, "Repeated threshold crossings do not spam greetings")


func _check_dealer() -> void:
	# Isolate these triggers from the continuing officer patrol.
	var officer := _actor(&"officer")
	var dealer := _actor(&"dealer")
	officer.set_physics_process(false)
	officer.position = Vector3(10, 0.15, -2.4)
	dealer.position = Vector3(-17, 0.15, -2.4)
	dealer._start_stop(0)
	dealer._event_cooldown = 0
	_player.position = Vector3(-15.2, 0.15, -2.4)
	await _frames(3)
	_check(dealer.mode == &"offer" and dealer.current_action == &"Psst", "Nearby dealer makes an offer using Psst")
	_player.camera.look_at(dealer.global_position + Vector3.UP * 1.05)
	_player.interaction_ray.force_raycast_update()
	_check(_player.interaction_ray.get_collider() == dealer, "Player's interaction ray reaches the dealer's moving body")
	_player._request_interaction()
	_check(dealer.current_action == &"HandOff", "Responding with E plays the handoff gesture")
	_player.position = Vector3(10, 0.15, -3.4)
	officer.position = Vector3(-13, 0.15, -2.4)
	await _frames(3)
	var initial_distance := dealer.global_position.distance_to(officer.global_position)
	_check(dealer.mode == &"flee" and dealer.current_action == &"Run", "Seeing a close officer interrupts the dealer's gesture with Run")
	await _frames(480)
	_check(dealer.global_position.distance_to(officer.global_position) > initial_distance + 4,
		"Dealer actually escapes away from the officer")
	_check(_clear_of_furniture(dealer), "Dealer's escape respects street furniture")


func _check_shots_and_death() -> void:
	var civilian := _actor(&"citizen2")
	civilian.position = Vector3(7, 0.15, -2)
	_player.position = Vector3(8, 0.15, -2)
	var stand := current_scene.get_node("PistolStand") as PistolPickup
	stand.interact(_player)
	await _frames(2)
	var weapon := _player.get("_pistol") as PistolWeapon
	_check(weapon != null, "Existing pistol equips alongside the population")
	if weapon != null:
		weapon.shot_audio.stream = null
		var origin := _player.global_position + Vector3.UP * 1.6
		weapon._on_fired(Transform3D(Basis.looking_at(Vector3.UP, Vector3.RIGHT), origin))
		_check(civilian.mode == &"fear" and civilian.current_action == &"Shocked", "A real shot triggers the citizen's fear animation")
		await _frames(200)
		_check(civilian.current_action == &"HandsUp", "Nearby frightened citizen raises her hands")
		await _frames(200)
		_check(civilian.mode == &"flee" and civilian.current_action == &"Flee", "Frightened citizen then flees")
	var boss := _actor(&"boss")
	boss.apply_weapon_damage(1000, "head")
	var death_position := boss.global_position
	await _frames(240)
	_check(boss.persona.is_dead() and boss.mode == &"dead" and boss.collision_layer == 0,
		"Lethal damage stops the ambient actor and releases its standing collision")
	_check(boss.persona.get_node("Ragdoll").is_active() and boss.global_position == death_position,
		"Existing physical corpse stays active without the schedule walking it away")
	var prop := boss.persona.get_node("MouthCigar")._prop as SmokingProp
	_check(not prop.smoke.emitting, "Boss's cigar stops smoking after death")
	_population.start_staff_conversation()
	_check(boss.mode == &"dead", "Social events cannot revive a dead boss")


func _check_recovery() -> void:
	var guard := _actor(&"security")
	guard.persona.knockout()
	await _frames(2)
	var position_when_down := guard.global_position
	await _frames(120)
	_check(guard.collision_layer == 0 and guard.global_position == position_when_down,
		"Knockout pauses the role and releases its standing capsule")
	guard.persona.recover()
	await _frames(3)
	_check(guard.collision_layer == 1 and guard._standing_body.collision_layer == 0,
		"Recovery restores one moving capsule without duplicate prefab collision")
	_check(guard.persona._animation_player.is_playing(), "Recovered guard resumes animation")


func _clear_of_furniture(actor: AuirelAmbientActor) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = actor.profile.body_radius * 0.9
	shape.height = actor.profile.body_height - 0.15
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = actor.global_position + Vector3.UP * (actor.profile.body_height / 2.0 + 0.04)
	query.exclude = _population.navigation.ignored
	query.collision_mask = 13
	return actor.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _actor(role: StringName) -> AuirelAmbientActor:
	return _population.actors[role] as AuirelAmbientActor


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
