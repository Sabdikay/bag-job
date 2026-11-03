extends SceneTree
## Run with: godot --headless --path . --script res://tests/safe_carry_smoke.gd

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var room := (load("res://scenes/levels/test_room.tscn") as PackedScene).instantiate()
	root.add_child(room)
	var safe := room.get_node("Safe") as CarryableSafe
	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	var left := player_scene.instantiate() as CharacterBody3D
	var right := player_scene.instantiate() as CharacterBody3D
	room.add_child(left)
	room.add_child(right)
	left.position = Vector3(-1.05, 0.02, -4.0)
	right.position = Vector3(1.05, 0.02, -4.0)
	await _frames(2)

	var left_handle := safe.get_node("Handles/LeftHandle") as Node3D
	var right_handle := safe.get_node("Handles/RightHandle") as Node3D
	_check(safe.request_handle(left, left_handle), "First approved carrier claims left handle")
	_check(safe.request_handle(right, right_handle), "Second approved carrier claims right handle")
	_check(safe.is_being_carried(), "Safe reports an active carrier state")
	_check(is_equal_approx(left.walk_speed, 4.0), "Carry does not mutate base player tuning")

	left.velocity = Vector3.RIGHT
	right.velocity = Vector3.RIGHT
	var start_x: float = safe.position.x
	await _frames(30)
	_check(safe.position.x > start_x, "Safe moves from carrier input")
	_check(safe.global_basis.is_equal_approx(Basis.IDENTITY), "Safe orientation remains fixed")

	safe.release_carrier(left)
	_check(safe.is_being_carried(), "Remaining carrier can continue alone")
	_check(safe.get_carrier_count() == 1, "Safe reports the solo carrier state")
	_check(left.velocity == Vector3.RIGHT, "Release leaves player movement available")
	var solo_start_x: float = safe.position.x
	await _frames(30)
	_check(safe.position.x > solo_start_x, "One carrier moves the safe at fallback speed")

	right.position = Vector3(20, 0.02, -4.0)
	await _frames(2)
	_check(not safe.is_being_carried(), "Distance releases the remaining handle")
	_check(right.get("_interaction_message") != "", "Distance release reports a message")
	right.queue_free()
	await _frames(2)
	_check(not safe.is_being_carried(), "Removing a carrier releases safe state")

	print("Safe carry smoke check: %s" % ("PASS" if _failures == 0 else "%d FAILURES" % _failures))
	quit(0 if _failures == 0 else 1)


func _frames(count: int) -> void:
	for _frame: int in range(count):
		await physics_frame
	await process_frame


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		_failures += 1
		push_error("FAIL: " + description)
