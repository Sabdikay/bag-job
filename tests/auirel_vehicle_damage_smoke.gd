extends SceneTree
## Godot --headless --fixed-fps 60 --path . --script res://tests/auirel_vehicle_damage_smoke.gd

const BAG := preload("res://scenes/objects/jewelry_duffel.tscn")
const PISTOL := preload("res://scenes/objects/pistol_weapon.tscn")
const CAR := preload("res://scenes/vehicles/street_car.tscn")
const OFFICE_WORKER := preload("res://scenes/characters/office_worker.tscn")
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(418)
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	var level := current_scene
	var actor := level.get_node("TestPlayer") as CharacterBody3D
	var parked := level.get_node("Vehicles/ParkedCar") as StreetCar
	var route := level.get_node("Vehicles/DistrictLane")
	var traffic := route.get_node("TrafficCar") as StreetCar
	var population := level.get_node("Population")
	actor.set_physics_process(false)
	if not population.ready_to_live:
		await population.population_ready
	var dispatch := level.get_node("PoliceDispatch") as AuirelPoliceDispatch
	dispatch.set_physics_process(false)
	for resident: AuirelAmbientActor in population.actors.values():
		resident.set_physics_process(false)
	for unit: AuirelPoliceUnit in dispatch.units:
		unit.set_physics_process(false)
		unit.car.set_drive(0, 0, true)
	parked.place_on_road(Transform3D(Basis.IDENTITY, Vector3(-15, 0.03, 14)))
	await _frames(80)
	_check_wheels(parked)
	await _check_cargo(level, actor, parked)
	parked.place_on_road(Transform3D(Basis.IDENTITY, Vector3(-7, 0.14, 14)))

	var weapon := PISTOL.instantiate() as PistolWeapon
	actor.equip_pistol(weapon)
	route.set_physics_process(false)
	traffic.set_drive(0, 0, true)
	await _frames(15)
	var driver := traffic.driver
	_shoot_driver(weapon, traffic, driver)
	await _frames(3)
	_check(not traffic.damage.panes[&"Windshield"].visible and traffic.damage.panes[&"FL"].visible,
		"A shot shatters only the windshield it passes through")
	_check(driver.is_dead() and traffic.driver == null and not traffic.powered,
		"The same shot kills the civilian at the wheel and the car stops taking throttle")
	await _frames(100)
	_check_cabin_body(driver, traffic)
	traffic.queue_free()

	for unit: AuirelPoliceUnit in dispatch.units:
		await _check_cruiser(actor, unit, weapon)

	await _check_collisions(level, actor, parked)
	parked.place_on_road(Transform3D(Basis.IDENTITY, Vector3(-15, 0.03, 14)))
	actor.global_position = Vector3(-24, 0.0, 14)
	await _frames(80)
	var bumper := parked.to_global(Vector3(0.0, 0.66, 2.15))
	var muzzle := parked.to_global(Vector3(0.0, 0.66, 4.5))
	for index: int in 10:
		_shoot(weapon, muzzle, bumper)
	_check(parked.damage.health == 0.0 and not parked.powered, "Solid body hits damage and disable the engine")
	_check(parked.get_node("Damage").get_child_count() > 0, "Heavy engine damage emits visible smoke")
	parked.start_engine()
	_check(not parked.powered, "A disabled engine cannot be restarted")
	await _check_cabin_blast(level, actor, parked)
	await _check_exterior_blast(level)
	level.queue_free()
	await process_frame
	print("Auirel vehicle damage smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_cargo(level: Node, actor: CharacterBody3D, car: StreetCar) -> void:
	var bags := level.get_node("JewelryBags") as Node3D
	for slot: int in 2:
		var side := 1.0 if slot == 0 else -1.0
		var bag := BAG.instantiate() as JewelryDuffel
		bag.ring_count = 12 + slot
		bag.position = bags.to_local(car.to_global(Vector3(side * 2.75, 0.32, -0.9)))
		bags.add_child(bag)
		actor.global_position = car.to_global(Vector3(side * 3.4, 0.18, -0.9))
		await _frames(3)
		_check(actor.loot_carrier.try_interact(bag), "Player picks up bag %d" % (slot + 1))
		var door := car.get_node("DoorRL" if slot == 0 else "DoorRR") as StreetCarDoor
		door.interact(actor)
		_check(door.get_prompt(actor).contains("Stow"), "Open rear door offers to stow the worn bag")
		door.interact(actor)
		_check(car.cargo._bags[slot] == bag and bag.visible and bag.freeze and actor.loot_carrier.worn_duffel == null,
			"Bag %d is visible and secured inside the car" % (slot + 1))
		door.interact(actor)
		_check(actor.loot_carrier.worn_duffel == bag and bag.ring_count == 12 + slot,
			"Retrieving bag %d preserves its contents" % (slot + 1))
		door.interact(actor)
		car.toggle_door("RL" if slot == 0 else "RR", false)
	_check(not car.cargo.has_space(), "Both bags fit in distinct rear-seat spots")
	car.global_position += Vector3(0, 0, 0.4)
	await _frames(4)
	for slot: int in 2:
		var bag := car.cargo._bags[slot]
		_check(is_instance_valid(bag) and bag.global_position.distance_to(car.cargo._mounts[slot].global_position) < 0.10,
			"Bag %d moves with the vehicle" % (slot + 1))


func _check_cruiser(actor: CharacterBody3D, unit: AuirelPoliceUnit, weapon: PistolWeapon) -> void:
	var car := unit.car
	var road := Vector3(-16.0, 0.03, 12.0) if car.name == &"PoliceSedan" else Vector3(-31.0, 0.03, 13.0)
	car.place_on_road(Transform3D(Basis.IDENTITY, road))
	await _frames(80)
	_check_wheels(car)
	for label_name: String in ["FrontPlate", "RearPlate"]:
		var plate := car.visuals.get_node(label_name) as Label3D
		_check(plate.visible and plate.text == car.registration, "%s has its own %s" % [car.name, label_name])
	_check(car.visuals._mirrors.size() == 2, "%s uses fitted live side mirrors" % car.name)
	for mirror: StreetCarMirror in car.visuals._mirrors:
		var size := mirror.mesh.get_aabb().size
		var view_size := Vector2(mirror._view.size)
		_check(size.x > size.y * 1.7 and mirror._glass.get_shader_parameter(&"horizontal_face")
			and absf(view_size.aspect() - size.x / size.y) < 0.02,
			"%s mirror on side %.0f has a horizontal frame and matching live view" % [car.name, mirror.side])
	var driver := unit.crew[0]
	_shoot_driver(weapon, car, driver.persona)
	await _frames(4)
	_check(driver.persona.is_dead() and not car.damage.panes[&"Windshield"].visible and car.driver == null,
		"%s has a penetrable windshield and a vulnerable driver" % car.name)
	unit.set_physics_process(true)
	await _frames(105)
	_check_cabin_body(driver.persona, car)
	var session := car.get_node("Session") as StreetCarSession
	actor.global_position = car.to_global(Vector3(2.3, 0.18, 0.3))
	await _frames(2)
	car.get_node("DoorFL").interact(actor)
	if session.occupant != actor:
		print("Cruiser entry diagnostics: stopped=%s, seated=%s, clear=%s, health=%.1f, crew seats=%s" % [
			car.is_stopped(), car.has_seated_crew(), car.door_has_clearance("FL"), car.damage.health,
			unit.crew.map(func(member: AuirelPoliceOfficer) -> int: return member.seat_index)])
	_check(session.occupant == actor and car.player_claimed, "The player can take the cleared %s" % car.name)
	if session.occupant == actor:
		await _frames(55)
		_check(car.powered and actor._damage_hitboxes.get_skeleton() == session._avatar_pose.get_skeleton(),
			"The player starts the cruiser and keeps seated hit detection")
		session.driving_camera.switch_view()
		session.driving_camera.follow(car, 0.0)
		_check(car.visuals._mirrors[0].is_processing(), "The cruiser's driver-side mirror renders in cabin view")
		if car.name == &"PoliceSUV":
			_check_player_driver_hit(actor, car)
		session.force_exit()
	await _frames(2)
	unit.set_physics_process(false)
	if car.name == &"PoliceSUV":
		var replacement_driver := unit.crew[1]
		var passenger := unit.crew[2]
		replacement_driver.place_in_car(car, 0)
		passenger.place_in_car(car, 1)
		var blast := car.to_global(Vector3(-2.3, 0.65, 0.1))
		var frag := GameGrenade.spawn(current_scene, 107, GrenadeModel.Kind.FRAG, Transform3D(Basis.IDENTITY, blast), Vector3.ZERO)
		var cover := frag._cover_ray(blast, car.damage.closest_body_point(blast))
		frag.detonate()
		await _frames(4)
		_check(car.damage.destroyed and replacement_driver.persona.is_dead() and passenger.persona.is_dead()
			and car.driver == null and not car.has_seated_crew(),
			"An exterior blast kills the seated police driver and passenger and clears the occupied seats (obstruction %s, wreck %s, seats %d/%d)" % [
				cover.get("collider"), car.damage.destroyed, replacement_driver.seat_index, passenger.seat_index])
	car.queue_free()
	await _frames(3)


func _check_player_driver_hit(actor: CharacterBody3D, car: StreetCar) -> void:
	var shooter := CharacterBody3D.new()
	current_scene.add_child(shooter)
	var weapon := PISTOL.instantiate() as PistolWeapon
	shooter.add_child(weapon)
	weapon.activate(shooter)
	var health_before: float = actor._health
	actor._health = 200.0
	_shoot_driver(weapon, car, actor)
	_check(actor._health < 200.0 and not actor._is_dead, "A shot into the occupied cabin damages the seated player")
	actor._health = health_before
	shooter.queue_free()


func _check_cabin_body(persona: Node3D, car: StreetCar) -> void:
	var ragdoll := persona.get_node("Ragdoll") as HumanoidRagdoll
	var pelvis := car.to_local(ragdoll.tumble_center())
	_check(ragdoll.is_active() and absf(pelvis.x) < 1.08 and absf(pelvis.z) < 2.0 and pelvis.y > 0.23,
		"%s supports the driver's ragdoll above the cabin floor (%s)" % [car.name, pelvis])


func _check_collisions(level: Node, actor: CharacterBody3D, car: StreetCar) -> void:
	var npc := level.get_node("Population").actors[&"officer"] as AuirelAmbientActor
	npc.set_physics_process(false)
	var start := Vector3(-23, 0.14, 14)
	var pose := Transform3D(Basis(Vector3.UP, PI * 0.5), start)
	var target := start + Vector3(3.0, 0.04, 0.0)
	car.place_on_road(pose)
	actor.global_position = target
	await _frames(3)
	car.start_engine()
	car.linear_velocity = Vector3.RIGHT * 7.0
	await _frames(20)
	_check(actor._health < actor.maximum_health and actor._vehicle_tumbling(), "A moving chassis can damage and tumble the on-foot player")
	actor.set_physics_process(true)
	await _frames(175)
	_check(not actor._vehicle_tumbling() and not actor._is_dead and actor._health < actor.maximum_health,
		"The player gets back up with the damage retained")
	actor.set_physics_process(false)
	actor.global_position = start + Vector3(-5, 0, 0)
	car.place_on_road(pose)
	npc.global_position = target
	await _frames(3)
	car.linear_velocity = Vector3.RIGHT * 6.0
	var ragdoll := npc.persona.get_node("Ragdoll") as HumanoidRagdoll
	var peak_height := 0.0
	for frame: int in 45:
		await physics_frame
		if ragdoll.is_active():
			peak_height = maxf(peak_height, ragdoll.tumble_center().y)
	_check(ragdoll.is_active() and not npc.persona.is_dead() and peak_height < 1.45,
		"A survivable hit makes the NPC tumble below the roof (peak %.2f m)" % peak_height)
	var pelvis := ragdoll.tumble_center()
	car.place_on_road(Transform3D(pose.basis, Vector3(pelvis.x, 2.05, pelvis.z)))
	car.freeze = true
	await _frames(2)
	var clear_feet := ragdoll.recovery_position(npc)
	_check(clear_feet.is_finite() and not car.blocks_standing_recovery(clear_feet, 0.34),
		"Recovery rejects the footprint of a chassis even when there is space underneath it")
	await _frames(150)
	_check(not ragdoll.is_active() and not npc.persona.is_dead() and absf(npc.global_position.y) < 0.3
		and not car.blocks_standing_recovery(npc.global_position, 0.34)
		and npc.persona._health < 100.0, "The surviving NPC gets up on the road and retains damage")
	car.place_on_road(pose)
	npc.global_position = target
	await _frames(3)
	car.linear_velocity = Vector3.RIGHT * 13.0
	await _frames(20)
	_check(npc.persona.is_dead() and npc.persona.get_node("Ragdoll").is_active(),
		"A heavy collision can kill an NPC and release their physical ragdoll")


func _check_wheels(car: StreetCar) -> void:
	var worst := 0.0
	var grounded := true
	var clearances: Array[float] = []
	var space := car.get_world_3d().direct_space_state
	for wheel: VehicleWheel3D in car._wheels:
		var tire := wheel.get_child(0) as MeshInstance3D
		var radius := tire.get_aabb().size.y * 0.5
		var position := tire.global_position
		var cast := PhysicsRayQueryParameters3D.create(position, position + Vector3.DOWN, 1, [car.get_rid()])
		var road := space.intersect_ray(cast)
		grounded = grounded and wheel.is_in_contact() and not road.is_empty() and is_equal_approx(wheel.wheel_radius, radius)
		if not road.is_empty():
			var gap: float = position.y - road.position.y - radius
			worst = maxf(worst, absf(gap))
			clearances.append(gap)
	_check(grounded and worst < 0.025, "%s tires meet the road surface (clearances %s m)" % [car.name, clearances])


func _check_cabin_blast(level: Node3D, actor: CharacterBody3D, car: StreetCar) -> void:
	var release := Transform3D(Basis.IDENTITY, car.to_global(Vector3(-1.45, 1.28, -0.20)))
	var launch := car.global_basis.x * 3.5 + Vector3.UP * 0.55
	var grenade := GameGrenade.spawn(level, 104, GrenadeModel.Kind.SMOKE, release, launch, actor)
	var entered := false
	for frame: int in 41:
		await physics_frame
		entered = entered or car.damage.contains_cabin(grenade.global_position)
	_check(not entered, "Closed passenger glass and doors stop a grenade at the exterior")
	grenade.queue_free()
	car.toggle_door("FR", true)
	await _frames(34)
	_check(car.visuals.is_door_open("FR"), "The passenger door opens for the throw")
	grenade = GameGrenade.spawn(level, 105, GrenadeModel.Kind.FRAG, release, launch, actor)
	entered = false
	var last_position := Vector3.ZERO
	for frame: int in 125:
		await physics_frame
		if not is_instance_valid(grenade):
			break
		last_position = car.to_local(grenade.global_position)
		entered = entered or car.damage.contains_cabin(grenade.global_position)
	_check(entered and car.damage.destroyed and not car.powered and car.damage.health == 0.0,
		"A live frag through the open door wrecks the car when its fuse ends inside (%s)" % last_position)
	_check(car.damage.panes.values().all(func(pane: MeshInstance3D) -> bool: return not pane.visible),
		"The cabin explosion shatters every remaining pane")
	_check(level.get_children().any(func(node: Node) -> bool: return node is GrenadeBurst and node.vehicle_blast),
		"The wreck has a dedicated cabin blast effect")


func _check_exterior_blast(level: Node3D) -> void:
	var center := Vector3(-41.0, 0.32, 14.2)
	var exposed: Array[StreetCar] = []
	for offset: Vector3 in [Vector3(3.2, 0, 0), Vector3(0, 0, 3.9)]:
		exposed.append(_place_test_car(level, center + offset))
	var shielded := _place_test_car(level, center + Vector3(-3.2, 0, 0))
	var distant := _place_test_car(level, center + Vector3(-7.5, 0, 0))
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 2.0, 3.0)
	collider.shape = box
	wall.position = center + Vector3(-1.5, 0.75, 0)
	wall.add_child(collider)
	level.add_child(wall)
	await _frames(80)
	var civilian := OFFICE_WORKER.instantiate() as Node3D
	StreetCarDriverPose.attach(exposed[0], civilian)
	var civilian_collider := civilian.get_node("CollisionBody") as StaticBody3D
	civilian_collider.collision_layer = 0
	civilian_collider.collision_mask = 0
	exposed[0].driver = civilian
	for car: StreetCar in exposed:
		car.start_engine()
	var grenade := GameGrenade.spawn(level, 106, GrenadeModel.Kind.FRAG, Transform3D(Basis.IDENTITY, center), Vector3.ZERO)
	_check(is_instance_valid(grenade) and not exposed.any(func(car: StreetCar) -> bool: return car.damage.contains_cabin(center)),
		"The frag lands outside both exposed cars")
	await _frames(112)
	for car: StreetCar in exposed:
		_check(car.damage.destroyed and car.damage.health == 0.0 and not car.powered
			and car.damage.panes.values().all(func(pane: MeshInstance3D) -> bool: return not pane.visible),
			"A nearby exterior frag wrecks %s and breaks its windows" % car.name)
		_check(level.get_children().any(func(node: Node) -> bool:
			return node is GrenadeBurst and node.vehicle_blast and node.global_position.distance_to(car.global_position) < 1.5),
			"%s has its own fireball at the car" % car.name)
	_check(not shielded.damage.destroyed and not distant.damage.destroyed, "Walls and distance protect other cars from the blast")
	_check(civilian.is_dead(), "The traffic driver dies in the exterior blast even with closed windows")


func _place_test_car(level: Node3D, point: Vector3) -> StreetCar:
	var car := CAR.instantiate() as StreetCar
	car.position = Vector3(point.x, 0.14, point.z)
	level.add_child(car, true)
	return car


func _shoot_driver(weapon: PistolWeapon, car: StreetCar, driver: Node3D) -> void:
	var hitboxes := driver.get_node("DamageHitboxes") as HumanoidHitboxController
	var head := hitboxes.get_hitbox_by_part("head").get_node("Shape") as CollisionShape3D
	var target := head.to_global(head.shape.get_debug_mesh().get_aabb().get_center())
	var local := car.to_local(target)
	_shoot(weapon, car.to_global(Vector3(local.x, local.y, 4.5)), target)


func _shoot(weapon: PistolWeapon, origin: Vector3, target: Vector3) -> void:
	weapon._on_fired(Transform3D(Basis.looking_at(origin.direction_to(target)), origin))


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(condition: bool, detail: String) -> void:
	if condition:
		print("PASS: ", detail)
	else:
		_failures += 1
		push_error("FAIL: " + detail)
