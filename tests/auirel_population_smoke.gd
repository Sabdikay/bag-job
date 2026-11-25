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
	_check(_population.actors.size() == 18, "All eighteen cast members spawn in Auirel")
	_check_authored_routines()
	await _check_seating()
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
			var route := actor.navigation.path(actor.global_position, stop.global_position, actor.uses_public_routes())
			all_reachable = all_reachable and not route.is_empty() \
				and Array(route).all(func(point: Vector3) -> bool: return actor.can_route_through(point))
			if not route.is_empty():
				all_reachable = all_reachable and route[-1].distance_to(stop.global_position) < 0.9
				if actor.uses_public_routes():
					for point: Vector3 in route:
						all_reachable = all_reachable and actor.navigation.is_public(point)
			all_animated = all_animated and not actor.persona._resolve_animation(stop.action).is_empty()
			all_animated = all_animated and not actor.persona._resolve_animation(stop.travel_action).is_empty()
		_check(all_reachable, "%s has reachable, clear work and patrol stops" % actor.role)
		_check(all_animated, "%s uses real imported action and travel clips" % actor.role)
		_check(_clear_of_furniture(actor), "%s spawns outside walls and furniture" % actor.role)
	var boss := _actor(&"boss")
	var officer := _actor(&"officer")
	_check(boss.global_position.z < -14 and _actor(&"security").global_position.z < -14,
		"Boss and security guard start in the safe office")
	_check(_actor(&"bouncer").global_position.distance_to(Vector3(-1.5, 0.1608, -5.85)) < 0.55,
		"Bouncer starts outside beside the main entrance")
	_check(_actor(&"bouncer2").global_position.distance_to(Vector3(-6.05, 0.1608, -5.85)) < 0.5,
		"Bouncer 2 starts outside on the west side of the entrance")
	_check(_actor(&"assistant").current_action == &"CheckoutTyping", "Assistant starts working the checkout")
	_check(boss.persona.has_node("MouthCigar") and officer.persona.find_child("CigarMouth", true, false) == null,
		"Only the boss smokes a cigar; the patrolling officer has none")
	_check(_actor(&"dealer").global_position.z < -19.0, "Dealer starts behind the back doors")
	_check(not _population.navigation.nearest(Vector3(7, 0.14, -21), true).is_finite(),
		"Public navigation cannot enter the rear alley")


func _check_seating() -> void:
	var boss := _actor(&"boss")
	await _frames(90)
	_check(boss.persona.global_position.distance_to(_population.boss_chair.global_position) < 0.03,
		"Boss sits on the office chair instead of standing beside it")
	_check(_population.boss_chair.global_position.distance_to(Vector3(-9.5, 0.16, -26.84)) < 0.04,
		"Occupied chair stays behind the desk without being pushed by hidden collision")
	var skeleton := boss.persona.find_child("Skeleton3D", true, false) as Skeleton3D
	var hip := skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin
	var knee := skeleton.get_bone_global_pose(skeleton.find_bone("LeftLowerLeg")).origin
	var foot := skeleton.get_bone_global_pose(skeleton.find_bone("LeftFoot")).origin
	_check(knee.z - hip.z > 0.25 and knee.y < hip.y and foot.y < 0.13,
		"Seated legs bend forward with shins down and feet near the floor")
	_check(String(boss.persona._animation_player.current_animation).begins_with("_seated/"),
		"Boss uses a seated cash-counting variant with authored hands and prop tracks")
	var inactive_collision := false
	for body: PhysicalBone3D in boss.persona.get_node("Ragdoll")._bodies:
		inactive_collision = inactive_collision or body.collision_layer != 0 or body.collision_mask != 0
	_check(not inactive_collision, "Inactive corpse bones do not collide with the chair or furniture")
	var bouncer := _actor(&"bouncer")
	bouncer._event_cooldown = 0
	bouncer.interact(_player)
	_check(bouncer.current_action == &"Idle", "Bouncer welcomes the player without the stop gesture")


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
	var public_routes := true
	var seated_frames := 0
	var extents: Dictionary = {}
	for actor: AuirelAmbientActor in _population.actors.values():
		origins[actor.role] = actor.global_position
		distances[actor.role] = 0.0
		seen[actor.role] = []
		extents[actor.role] = AABB(actor.global_position, Vector3.ZERO)
	# Let real schedules and physical path following run, including both office
	# arches, crowded pavements, the curb ramp and staff conversation rendezvous.
	for frame: int in 21600:
		await physics_frame
		for actor: AuirelAmbientActor in _population.actors.values():
			distances[actor.role] = maxf(distances[actor.role], actor.global_position.distance_to(origins[actor.role]))
			extents[actor.role] = (extents[actor.role] as AABB).expand(actor.global_position)
			if actor.uses_public_routes():
				public_routes = public_routes and actor.navigation.is_public(actor.global_position)
			if not seen[actor.role].has(actor.current_action):
				seen[actor.role].append(actor.current_action)
			if frame % 180 == 0:
				clear = clear and _clear_of_furniture(actor) and actor.global_position.y > -0.03
		var boss := _actor(&"boss")
		boss_visited = boss_visited or boss.global_position.z > -12.5
		boss_returned = boss_returned or (boss_visited and boss.global_position.z < -15.0)
		boss_conversed = boss_conversed or boss.mode == &"talk"
		if boss._seat.seated and boss._seat.amount > 0.98:
			seated_frames += 1
		office_guard = office_guard and _actor(&"security").global_position.z < -13.0
		entrance_bouncer = entrance_bouncer and _actor(&"bouncer").global_position.distance_to(origins[&"bouncer"]) < 2.0
	_check(clear, "Moving actors stay above ground and outside walls and furniture")
	_check(public_routes, "Citizens and police stay out of both alleys throughout the full circuit")
	_check(seated_frames > 21600 * 0.82, "Boss spends most of the day seated in the office")
	_check(boss_visited and boss_returned, "Boss walks from the safe office into the showroom and back")
	_check(office_guard and distances[&"security"] > 4.0, "Security walks around the office and stays with the safe")
	_check(entrance_bouncer, "Bouncer remains on entrance duty")
	_check(distances[&"bouncer2"] > 0.35 and distances[&"bouncer2"] < 2.0,
		"Bouncer 2 walks a short circuit and stays by the entrance")
	_check([&"ArmsCrossed", &"Earpiece", &"GuardStance", &"Idle", &"Walk"].all(
		func(clip: StringName) -> bool: return seen[&"bouncer2"].has(clip)),
		"Bouncer 2 plays every routine clip during entrance duty")
	_check(distances[&"officer"] > 18, "Officer completes the street patrol")
	for role: StringName in [&"officer", &"citizen", &"citizen2"]:
		var bounds: AABB = extents[role]
		_check(bounds.position.x < -32 and bounds.end.x > 27 and bounds.position.z < -19 and bounds.end.z > 18,
			"%s reaches the west, east, north and south public streets" % role)
	_check(distances[&"citizen"] > 15 and distances[&"citizen2"] > 15, "Both citizens walk the street rather than pacing in place")
	_check(distances[&"salesman"] > 7 and distances[&"assistant"] > 4, "Both sales staff walk between shop duties")
	_check(seen[&"salesman"].has(&"InspectLoupe") and seen[&"assistant"].has(&"CheckoutTyping"),
		"Salesman inspects jewelry and assistant returns to checkout work")
	_check(_population.conversation_count > 0 and boss_conversed, "Staff converse with each other and with the visiting boss")
	_check(seen[&"dealer"].has(&"PhoneCall") and seen[&"dealer"].has(&"Walk"),
		"Dealer walks the alleys and uses his phone")
	var prop := _actor(&"boss").persona.get_node("MouthCigar")._prop as SmokingProp
	_check(prop.smoke.emitting, "Boss's mouth cigar emits smoke throughout his routines")


func _check_greeting() -> void:
	_population._social_clock = 10000.0
	for actor: AuirelAmbientActor in _population.actors.values():
		if actor.mode in [&"meet", &"wait_social", &"talk"]:
			actor.cancel_social()
	var salesman := _actor(&"salesman")
	salesman._event_cooldown = 0
	_player.position = Vector3(0, 0.17, -2.6)
	await _frames(2)
	var before := salesman.greeted_count
	_player.position = Vector3(0, 0.17, -5.8)
	await _frames(2)
	_check(salesman.greeted_count == before, "The salesman stays on duty as the player approaches from outside")
	_player.position = Vector3(-3.8, 0.17, -8.0)
	await _frames(2)
	_check(salesman.greeted_count == before + 1, "Crossing the front threshold triggers the salesman's greeting")
	for frame: int in 1200:
		await physics_frame
		if salesman.current_action == &"Greet":
			break
	_check(salesman.current_action == &"Greet" and salesman.global_position.z < -7.35,
		"Salesman approaches and greets the player from inside")
	_player.position = Vector3(0, 0.17, -2.6)
	await _frames(2)
	_player.position = Vector3(-3.8, 0.17, -8.0)
	await _frames(2)
	_check(salesman.greeted_count == before + 1, "Repeated threshold crossings do not spam greetings")
	var bouncer2 := _actor(&"bouncer2")
	_player.global_position = bouncer2.global_position + Vector3(1.4, 0.04, -0.4)
	await _frames(2)
	_player.camera.look_at(bouncer2.global_position + Vector3.UP * 1.1)
	_player.interaction_ray.force_raycast_update()
	_check(_player.interaction_ray.get_collider() == bouncer2, "Player can aim at Bouncer 2 to interact")
	_player._request_interaction()
	_check(bouncer2.mode == &"greet" and bouncer2.current_action == &"Idle",
		"E gets a neutral welcome from Bouncer 2")


func _check_dealer() -> void:
	# Isolate these triggers from the continuing officer patrol.
	var officer := _actor(&"officer")
	var dealer := _actor(&"dealer")
	var shop := current_scene.get_node("DealerShop") as DealerShop
	_check(_player.pocket_cash == 1000, "Auirel starts with $1,000 for dealer purchases")
	_player.pocket_cash = 0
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
	_check(shop.visible and shop._offers.size() == 2 and shop._buy.disabled and _player.joint_stock == 0, "E shows both smoke products and blocks unfunded purchases")
	_player.pocket_cash = 55
	shop._refresh()
	shop._buy.pressed.emit()
	_check(dealer.current_action == &"HandOff", "Buying in the menu plays the handoff gesture")
	_check(_player.joint_stock == 1 and _player.pocket_cash == 35, "Joint handoff debits $20 and adds one item")
	(shop._list.get_child(1) as Button).pressed.emit()
	await process_frame
	shop._buy.pressed.emit()
	_check(_player.cigar_stock == 1 and _player.pocket_cash == 0, "The menu sells a cigar for $35")
	shop.close_shop()
	_player._request_quick_slot(4)
	_check(_player.cigar_stock == 0 and _player.joint_stock == 1 and _player.inventory_smoking and _player._smoke_kind == 4,
		"Q lights the latest purchase and spends one cigar")
	_player._request_quick_slot(4)
	_check(_player._smoke_state == SmokingVisual.PINNED and _player.joint_stock == 1,
		"Double-tapping Q pins the current item without spending more stock")
	_player.position = Vector3(10, 0.15, -3.4)
	officer.position = Vector3(-13, 0.15, -2.4)
	await _frames(3)
	var initial_distance := dealer.global_position.distance_to(officer.global_position)
	_check(dealer.mode == &"flee" and dealer.current_action == &"Run", "Seeing a close officer interrupts the dealer's gesture with Run")
	await _frames(480)
	_check(dealer.global_position.distance_to(officer.global_position) > initial_distance + 4,
		"Dealer actually escapes away from the officer")
	_check(_clear_of_furniture(dealer), "Dealer's escape respects street furniture")
	for frame: int in 4800:
		await physics_frame
		if dealer.mode == &"hide":
			break
	_check(dealer.mode == &"hide" and not dealer.navigation.is_public(dealer.global_position),
		"Dealer runs into an alley hideout rather than stopping in the street")
	_check(not _population.police_near(dealer, 100.0), "Hideout breaks the officer's line of sight behind buildings")
	# A civilian encounter uses the same rendezvous and gesture mechanism.
	officer.position = Vector3(-34, 0, -24)
	dealer.position = Vector3(14.2, 0.15, -2.8)
	dealer._start_stop(3)
	var citizen := _actor(&"citizen")
	citizen.position = Vector3(17, 0.15, -2.8)
	citizen.mode = &"routine"
	var customers_before: int = _population.customer_count
	_check(_population.start_customer_conversation(citizen), "Dealer can approach a civilian customer on the street")
	for frame: int in 1200:
		await physics_frame
		if _population.customer_count > customers_before:
			break
	_check(_population.customer_count > customers_before and dealer.mode == &"talk" and citizen.mode == &"talk",
		"Dealer and civilian face each other and exchange contextual gestures")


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
		_check(_actor(&"bouncer2").current_action == &"StopGesture",
			"Bouncer 2 reserves the stop gesture for the alarm")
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
	var capsule_node: CollisionShape3D
	for child: Node in actor.get_children():
		if child is CollisionShape3D:
			capsule_node = child
	var shape := CapsuleShape3D.new()
	shape.radius = (capsule_node.shape as CapsuleShape3D).radius * 0.9
	shape.height = (capsule_node.shape as CapsuleShape3D).height - 0.15
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = capsule_node.global_position + Vector3.UP * 0.04
	var excluded: Array[RID] = _population.navigation.ignored.duplicate()
	if actor._seat != null and actor._seat.amount > 0:
		excluded.append(actor._seat.chair.get_rid())
		if actor._seat.desk != null:
			excluded.append(actor._seat.desk.get_rid())
	query.exclude = excluded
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
