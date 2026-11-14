extends SceneTree

var failures: int = 0
var max_hand_step: float = 0.0
var previous_hand := Vector3.INF
var sample_motion: bool = false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var lab := (load("res://scenes/guard_combat_lab.tscn") as PackedScene).instantiate()
	root.add_child(lab)
	current_scene = lab
	for frame in range(10):
		await physics_frame
	var guard: CharacterBody3D = lab.guards[0]
	var player: CharacterBody3D = lab.player
	player.set_physics_process(false)
	player.global_position = Vector3(60, 0, 60)
	player.set("_health", 10000.0)
	for actor: CharacterBody3D in lab.guards:
		_check(actor.get("_unarmed_idle") != &"" and actor.get("_unarmed_walk") != &"", "%s has native idle and walk clips" % actor.name)
	guard.state = guard.State.PATROL
	guard.suspicion = 0.0
	guard.set("_memory", 0.0)
	guard.set("_visible", false)
	for frame in range(30):
		await physics_frame
	_check(guard.weapon_draw_weight == 0.0 and not guard.weapon_mount.visible, "Patrol pistol is holstered")
	_check(not String(guard._animation.current_animation).begins_with("armed/"), "Patrol uses original unarmed locomotion")
	await _capture(guard, "patrol")
	guard.global_position = Vector3(-8, 0.05, -7)
	guard.rotation = Vector3.ZERO
	guard.velocity = Vector3.ZERO
	player.global_position = Vector3(-8, 0.05, -3)
	guard.state = guard.State.COMBAT
	guard.suspicion = 1.0
	guard.last_known = player.global_position
	guard.set("_visible", true)
	guard.set("_memory", 18.0)
	guard.set("_cover_timer", 100.0)
	guard.set("_stance_time", 100.0)
	var shots: int = guard.shots_fired
	for frame in range(12):
		await physics_frame
	_check(guard.weapon_draw_weight > 0.0 and guard.weapon_draw_weight < 1.0, "Drawing takes time instead of snapping")
	_check(guard.shots_fired == shots, "No shots during drawing")
	for frame in range(90):
		await physics_frame
	_check(guard.weapon_draw_weight == 1.0 and guard.weapon_mount.visible, "Confirmed threat draws pistol")
	_check(String(guard._animation.current_animation).begins_with("armed/"), "Combat uses armed locomotion")
	await _capture(guard, "armed")
	guard.set("_cooldown", 100.0)
	var skeleton: Skeleton3D = guard._body_aim.get_skeleton()
	skeleton.skeleton_updated.connect(func() -> void:
		if sample_motion:
			var hand := skeleton.get_bone_global_pose(skeleton.find_bone("RightHand")).origin
			if previous_hand.is_finite():
				max_hand_step = maxf(max_hand_step, hand.distance_to(previous_hand))
			previous_hand = hand
	)
	sample_motion = true
	for frame in range(120):
		await process_frame
	sample_motion = false
	_check(max_hand_step < 0.08, "Stationary grip has no large frame-to-frame jumps")
	print("Max rendered hand step: ", max_hand_step, " (headless sampling is not visual acceptance)")
	guard.state = guard.State.SEARCH
	guard.set("_memory", 10.0)
	player.global_position = Vector3(60, 0, 60)
	for frame in range(30):
		await physics_frame
	_check(guard.weapon_draw_weight == 1.0, "Brief loss of sight keeps pistol drawn")
	guard.set("_memory", 0.0)
	for frame in range(90):
		await physics_frame
	_check(guard.weapon_draw_weight == 0.0 and not guard.weapon_mount.visible, "Returning to patrol holsters pistol")
	print("Guard weapon failures: ", failures)
	lab.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _capture(guard: CharacterBody3D, stage: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var camera := Camera3D.new()
	guard.get_parent().add_child(camera)
	camera.global_position = guard.global_position + Vector3(2, 1.6, 2)
	camera.look_at(guard.global_position + Vector3.UP)
	camera.current = true
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/bag-guard-weapon-%s.png" % stage)
	camera.queue_free()

func _check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		push_error(message)
