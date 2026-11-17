extends SceneTree

var _failures: int = 0
var _steps: Array[int] = []
var _player: CharacterBody3D
var _audio: FootstepController
var _release_test_voice: bool = true


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	collision.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(collision)
	world.add_child(floor_body)
	_player = (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
	world.add_child(_player)
	_player.set_physics_process(false)
	_audio = _player.get_node("Footsteps") as FootstepController
	_audio.step_played.connect(_on_step)
	await _move(Vector2.ZERO, false, false, 30)
	_check(_steps.is_empty(), "Idle is silent")
	_check(not _audio._contact_animations.is_empty(), "Locomotion has private animation contact tracks")
	var walk_count: int = 0
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_steps.clear()
		await _move(direction, false, false, 90)
		_check(_steps.size() >= 2, "Walking direction %s plays contacts" % direction)
	# Measure steady cadence over enough contacts for different recording lengths.
	_steps.clear()
	await _move(Vector2.RIGHT, false, false, 360)
	walk_count = _steps.size()
	var animation_player := _player.get_node("CoolGuy/AnimationPlayer") as AnimationPlayer
	var walk_animation := animation_player.current_animation
	await _move(Vector2.UP, true, false, 60)
	var run_animation := animation_player.current_animation
	_check(not run_animation.is_empty() and run_animation != walk_animation, "Sprinting plays a distinct run animation")
	_check(_audio._contact_animations.has(run_animation), "Running has private animation contact tracks")
	_steps.clear()
	await _move(Vector2.UP, true, false, 360)
	_check(_steps.size() > walk_count, "Running has more contacts than walking")
	await _move(Vector2.ZERO, false, false, 30)
	_steps.clear()
	await _move(Vector2.ZERO, false, false, 60)
	_check(_steps.is_empty(), "Stopped player is silent")
	await _move(Vector2.UP, false, true, 1)
	_steps.clear()
	await _move(Vector2.UP, false, false, 25)
	_check(not _player.is_on_floor() and _steps.is_empty(), "Jump and airborne movement are silent")
	_player.position = Vector3(0, 8, 0)
	_player.velocity = Vector3(4, -1, 0)
	_steps.clear()
	await _move(Vector2.RIGHT, false, false, 30)
	_check(_steps.is_empty(), "Falling and teleport are silent")
	await _move(Vector2.ZERO, false, false, 120)
	_steps.clear()
	for frame: int in range(90):
		_player.velocity.x = 0.02
		await _move(Vector2.ZERO, false, false, 1)
	_check(_steps.is_empty(), "Physics jitter is silent")
	_audio.use_animation_contacts = false
	_audio._contact_animations.clear()
	_steps.clear()
	await _move(Vector2.RIGHT, false, false, 90)
	_check(_steps.size() >= 2, "Distance fallback plays steps")
	_audio.stop()
	_audio._cooldown = 0.0
	_release_test_voice = false
	_audio._request_step()
	var stream_before: AudioStream = _audio.stream
	var count_before: int = _steps.size()
	_audio._request_step()
	_check(_audio.playing and _steps.size() == count_before and _audio.stream == stream_before
		and _audio.max_polyphony == 1, "Busy voice does not restart or overlap")
	print("Footstep smoke: %s" % ("PASS" if _failures == 0 else "%d FAILURES" % _failures))
	quit(0 if _failures == 0 else 1)


func _move(direction: Vector2, sprint: bool, jump: bool, frames: int) -> void:
	for frame: int in range(frames):
		_player.call("set_server_input", direction, sprint, jump, 0.0, 0.0)
		_player.call("_simulate_server_movement", 1.0 / 60.0)
		await physics_frame
		await process_frame


func _on_step(index: int) -> void:
	# Fixed-fps advances simulation faster than the audio mixer wall clock.
	if _release_test_voice:
		_audio.stop()
	_check(_audio.pitch_scale >= 0.95 and _audio.pitch_scale <= 1.05, "Pitch stays in range")
	_check(absf(_audio.volume_db - _audio.footstep_volume_db) <= _audio.volume_variation_db + 0.001, "Gain stays in range")
	if not _steps.is_empty():
		_check(index != _steps.back(), "No consecutive sample repeats")
	_steps.append(index)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
