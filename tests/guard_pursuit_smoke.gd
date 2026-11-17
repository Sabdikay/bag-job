extends SceneTree

var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	for frame in range(20):
		await physics_frame
	var room := world.get_node("Props/GuardRoom")
	var guard: CharacterBody3D = room.guards[0]
	var other: CharacterBody3D = room.guards[1]
	other.set_physics_process(false)
	other.global_position = Vector3(33, 0, 9)
	var player: CharacterBody3D = guard.target
	player.set_physics_process(false)
	player.set("_health", 10000.0)
	player.global_position = Vector3(15, 0.05, -3)
	guard.global_position = Vector3(17, 0.05, -3)
	guard.rotation.y = -PI / 2
	guard.set("_cover_timer", 100.0)
	for frame in range(75):
		await physics_frame
	_check(guard.state == guard.State.COMBAT, "Guard identifies the player")
	player.global_position = Vector3(10, 0.05, -3)
	for frame in range(15):
		await physics_frame
	var witnessed: Vector3 = guard.last_known
	player.global_position = Vector3(9, 0.05, -8)
	for frame in range(15):
		await physics_frame
	_check(guard.state == guard.State.SEARCH, "Losing sight starts active pursuit, not patrol")
	_check(guard.last_known.distance_to(witnessed) < 0.1, "No tracking hidden player through walls")
	# Keep the player unseen so the guard must actually cross the doorway,
	# rather than legitimately stop to fire as soon as sight is regained.
	player.global_position = Vector3(-50, 0.05, -50)
	var start := guard.global_position
	var crossed := false
	var reacquired := false
	for frame in range(600):
		await physics_frame
		crossed = crossed or guard.global_position.x < 11.5
		if crossed:
			break
	_check(guard.global_position.distance_to(start) > 2.0, "Guard physically pursues instead of waiting")
	_check(crossed, "Guard crosses the doorway into the showroom")
	player.global_position = Vector3(9, 0.05, -8)
	for frame in range(180):
		await physics_frame
		reacquired = reacquired or guard.state == guard.State.COMBAT
	_check(reacquired, "Guard reacquires player after rounding the corner")
	print("Pursuit end: ", guard.global_position, " state ", guard.state)
	print("Guard pursuit failures: ", failures)
	world.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		push_error(message)
