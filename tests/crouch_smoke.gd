extends SceneTree
## Run with: godot --headless --path . --fixed-fps 60 --script res://tests/crouch_smoke.gd

var _failures: int = 0
var _player: CharacterBody3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	_add_box(world, Vector3(20.0, 1.0, 20.0), Vector3(0.0, -0.5, 0.0))
	_player = (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
	world.add_child(_player)
	_player.set_physics_process(false)
	await _simulate(Vector2.ZERO, false, false, 30)

	var collision := _player.get_node("CollisionShape3D") as CollisionShape3D
	var capsule := collision.shape as CapsuleShape3D
	var camera := _player.get_node("Camera3D") as Camera3D
	var hitboxes := _player.get_node("DamageHitboxes") as Node3D
	var standing_camera_y: float = camera.position.y
	var standing_hitbox_y: float = hitboxes.position.y

	await _simulate(Vector2.ZERO, false, true, 15)
	_check(_player.is_crouching, "Ctrl intent enters crouch")
	_check(is_equal_approx(capsule.height, _player.CROUCH_HEIGHT), "Crouch shortens the movement capsule")
	_check(camera.position.y < standing_camera_y - 0.25, "Crouch lowers the first-person camera")
	_check(hitboxes.position.y < standing_hitbox_y - 0.2, "Crouch lowers damage volumes")
	_check(_player._bone_hips >= 0 and _player._bone_left_upper_leg >= 0 and _player._bone_right_lower_leg >= 0,
		"CoolGuy rig exposes the crouch leg chain")
	_check(_player._crouch_weight > 0.9, "Procedural leg pose reaches full crouch weight")
	_check(_player._left_foot_target != null and _player._right_foot_target != null,
		"Crouch keeps both feet planted with leg IK")

	_player.position = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	await _simulate(Vector2.UP, true, true, 60)
	var crouch_distance: float = absf(_player.position.z)
	_check(crouch_distance > 1.2 and crouch_distance < _player.walk_speed, "Crouch uses bounded low-speed movement")
	_check(_player.locomotion_animation != &"Run_loop", "Crouch cannot sprint")

	_player.position = Vector3(0.0, 0.02, 0.0)
	_player.velocity = Vector3.ZERO
	await _simulate(Vector2.ZERO, false, true, 5)
	var ceiling := _add_box(world, Vector3(2.0, 0.2, 2.0), Vector3(0.0, 1.4, 0.0))
	await physics_frame
	_player.set_server_input(Vector2.ZERO, false, false, 0.0, 0.0)
	_player._update_authoritative_crouch()
	_check(_player.is_crouching, "Low ceiling prevents standing")
	_check(is_equal_approx(capsule.height, _player.CROUCH_HEIGHT), "Blocked stand keeps the short capsule")
	ceiling.position = Vector3(5.0, 1.4, 0.0)
	await physics_frame
	_player.position.y = 0.02
	_player._update_authoritative_crouch()
	for _frame: int in range(15):
		_player._update_crouch_presentation(1.0 / 60.0)
	_check(not _player.is_crouching, "Player stands after headroom becomes available")
	_check(is_equal_approx(capsule.height, _player.STANDING_HEIGHT), "Standing restores capsule height")
	_check(absf(camera.position.y - standing_camera_y) < 0.05, "Standing restores camera height")

	await _simulate(Vector2.ZERO, false, true, 10)
	var crouched_y: float = _player.position.y
	await _simulate(Vector2.ZERO, true, true, 1)
	_check(_player.position.y <= crouched_y + 0.01 and _player.velocity.y <= 0.01, "Crouch blocks jumping")
	_player.server_reset_to_spawn()
	_check(not _player.is_crouching and is_equal_approx(capsule.height, _player.STANDING_HEIGHT),
		"Reset clears crouch state")

	_player = null
	ceiling = null
	capsule = null
	collision = null
	camera = null
	hitboxes = null
	current_scene = null
	world.queue_free()
	await process_frame
	await process_frame
	print("Crouch smoke check: %s" % ("PASS" if _failures == 0 else "%d FAILURES" % _failures))
	quit(0 if _failures == 0 else 1)


func _simulate(direction: Vector2, sprinting: bool, crouching: bool, frames: int) -> void:
	for _frame: int in range(frames):
		_player.set_server_input(direction, sprinting, false, 0.0, 0.0, Vector2.ZERO, crouching)
		_player._simulate_server_movement(1.0 / 60.0)
		_player._update_crouch_presentation(1.0 / 60.0)
		await physics_frame


func _add_box(parent: Node3D, size: Vector3, position: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.position = position
	body.add_child(collision)
	parent.add_child(body)
	return body


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: %s" % message)
	else:
		_failures += 1
		push_error("FAIL: %s" % message)
