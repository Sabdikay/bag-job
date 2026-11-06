extends SceneTree
## Run with: godot --headless --path . --script res://tests/pistol_smoke.gd

var _failures: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/greybox_test_room.tscn") as PackedScene
	_check(scene != null, "Greybox scene loads with pistol integration")
	if scene == null:
		_finish()
		return
	var room := scene.instantiate()
	root.add_child(room)
	await process_frame
	_check(room.has_node("Props/PistolStand"), "Pistol stand is present")
	_check(room.has_node("Props/PistolStand/Weapon/CartoonPistol"), "Pistol scene is present")
	_check(room.has_node("Props/PistolStand/Weapon/ShotAudio"), "Pistol shot audio is present")
	_check(room.has_node("Props/PistolStand/Weapon/CockingAudio"), "Pistol cocking audio is present")
	_check(room.has_node("Props/PistolStand/Weapon/LoadingAudio"), "Pistol loading audio is present")
	_check(room.has_node("TestPlayer/Camera3D/PistolMount"), "Player pistol mount is present")
	for action: StringName in [&"shoot", &"reload", &"toggle_fire_mode"]:
		_check(InputMap.has_action(action), "Pistol input action exists: %s" % action)
		_check(not InputMap.action_get_events(action).is_empty(), "Pistol input is bound: %s" % action)
	room.queue_free()
	await process_frame
	_finish()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: %s" % message)
	else:
		_failures += 1
		push_error("FAIL: %s" % message)


func _finish() -> void:
	print("Pistol smoke check: %s" % ("PASS" if _failures == 0 else "%d FAILURES" % _failures))
	quit(0 if _failures == 0 else 1)
