extends SceneTree
## Godot --headless --fixed-fps 60 --path . --script res://tests/auirel_vehicle_damage_smoke.gd

const BAG := preload("res://scenes/objects/jewelry_duffel.tscn")
const PISTOL := preload("res://scenes/objects/pistol_weapon.tscn")
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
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
	await _check_cargo(level, actor, parked)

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

	for unit: AuirelPoliceUnit in dispatch.units:
		await _check_cruiser(actor, unit, weapon)

	await _check_collisions(level, actor, parked)
	parked.place_on_road(Transform3D(Basis.IDENTITY, Vector3(-15, 0.03, 14)))
	actor.global_position = Vector3(-24, 0.0, 14)
	await _frames(3)
	var bumper := parked.to_global(Vector3(0.0, 0.66, 2.15))
	var muzzle := parked.to_global(Vector3(0.0, 0.66, 4.5))
	for index: int in 10:
		_shoot(weapon, muzzle, bumper)
	_check(parked.damage.health == 0.0 and not parked.powered, "Solid body hits damage and disable the engine")
	_check(parked.get_node("Damage").get_child_count() > 0, "Heavy engine damage emits visible smoke")
	parked.start_engine()
	_check(not parked.powered, "A disabled engine cannot be restarted")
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
	var x := -16.0 if car.name == &"PoliceSedan" else -27.0
	car.place_on_road(Transform3D(Basis.IDENTITY, Vector3(x, 0.03, 12)))
	await _frames(25)
	for label_name: String in ["FrontPlate", "RearPlate"]:
		var plate := car.visuals.get_node(label_name) as Label3D
		_check(plate.visible and plate.text == car.registration, "%s has its own %s" % [car.name, label_name])
	_check(car.visuals._mirrors.size() == 2, "%s uses fitted live side mirrors" % car.name)
	var driver := unit.crew[0]
	_shoot_driver(weapon, car, driver.persona)
	await _frames(4)
	_check(driver.persona.is_dead() and not car.damage.panes[&"Windshield"].visible and car.driver == null,
		"%s has a penetrable windshield and a vulnerable driver" % car.name)
	unit.set_physics_process(true)
	await _frames(105)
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
	car.queue_free()
	unit.set_physics_process(false)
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


func _check_collisions(level: Node, actor: CharacterBody3D, car: StreetCar) -> void:
	var npc := level.get_node("Population").actors[&"officer"] as AuirelAmbientActor
	npc.set_physics_process(false)
	var start := Vector3(-21, 0.03, 8)
	car.place_on_road(Transform3D(Basis.IDENTITY, start))
	actor.global_position = start + Vector3(0.0, 0.04, 3.3)
	await _frames(3)
	car.start_engine()
	car.linear_velocity = Vector3.BACK * 7.0
	await _frames(20)
	_check(actor._health < actor.maximum_health and actor._vehicle_tumbling(), "A moving chassis can damage and tumble the on-foot player")
	actor.set_physics_process(true)
	await _frames(175)
	_check(not actor._vehicle_tumbling() and not actor._is_dead and actor._health < actor.maximum_health,
		"The player gets back up with the damage retained")
	actor.set_physics_process(false)
	actor.global_position = start + Vector3(-4, 0, 0)
	car.place_on_road(Transform3D(Basis.IDENTITY, start))
	npc.global_position = start + Vector3(0.0, 0.04, 3.3)
	await _frames(3)
	car.linear_velocity = Vector3.BACK * 13.0
	await _frames(20)
	_check(npc.persona.is_dead() and npc.persona.get_node("Ragdoll").is_active(),
		"A heavy collision can kill an NPC and release their physical ragdoll")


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
