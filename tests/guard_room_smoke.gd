extends SceneTree

var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	for frame in range(10):
		await physics_frame
	var room := world.get_node("Props/GuardRoom")
	_check(room.guards.size() == 2, "Embedded room spawns both guards")
	_check(world.find_children("Armor", "", true, false).is_empty(), "Test Room patrols and annex guards have no armor")
	for guard: CharacterBody3D in room.guards:
		_check(guard.target == world.get_node("TestPlayer"), "Guards target the existing player")
		_check(guard.patrol_points[0].x > 12.0, "Patrol points are in the annex, not the showroom")
	var query := PhysicsRayQueryParameters3D.create(Vector3(10, 1, -3), Vector3(15, 1, -3), 1)
	_check(world.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "Doorway has no blocking wall")
	var overlap := PhysicsShapeQueryParameters3D.new()
	var probe := SphereShape3D.new()
	probe.radius = 0.03
	overlap.shape = probe
	overlap.transform.origin = Vector3(12.1, 1.0, 3.0)
	overlap.collision_mask = 1
	_check(world.get_world_3d().direct_space_state.intersect_shape(overlap).size() == 1, "Shared wall has one collider, not two overlapping walls")
	var path := NavigationServer3D.map_get_path(room.guards[0].agent.get_navigation_map(), Vector3(17, 0.5, -3), Vector3(10, 0.5, -3), true)
	_check(not path.is_empty() and path[path.size() - 1].x < 11.0, "Navigation connects annex and showroom")
	var guard: CharacterBody3D = room.guards[0]
	guard.target.global_position = room.to_global(Vector3(0, 0, 4))
	_check(not guard.has_clear_shot(room.to_global(Vector3(0, 1.2, -4))), "Full wall blocks muzzle lane")
	guard.target.global_position = room.to_global(Vector3(-6, 0, 0))
	_check(not guard.has_clear_shot(room.to_global(Vector3(-6, 0.8, -6))), "Low cover blocks crouched muzzle")
	_check(guard.has_clear_shot(room.to_global(Vector3(-6, 1.8, -6))), "Standing muzzle clears low cover")
	_check(world.restart_round(), "Room restart accepted")
	for frame in range(10):
		await physics_frame
	room = world.get_node("Props/GuardRoom")
	_check(room.guards.size() == 2, "Restart rebuilds guards without duplicates")
	_check(world.find_children("Armor", "", true, false).is_empty(), "Restart keeps Test Room guards unarmored")
	print("Guard room failures: ", failures)
	world.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
	else:
		print("PASS: ", message)
