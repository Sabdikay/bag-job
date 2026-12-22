extends SceneTree
## Run with: godot --headless --path . --script res://tests/greybox_smoke.gd

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var room_resource := load("res://scenes/greybox_test_room.tscn") as PackedScene
	if room_resource == null:
		push_error("Cannot load the greybox room.")
		quit(1)
		return

	var room := room_resource.instantiate()
	root.add_child(room)
	current_scene = room
	var player := room.get_node("TestPlayer") as CharacterBody3D
	var spawn := player.global_transform
	var spawn_camera_pitch: float = (player.get_node("Camera3D") as Camera3D).rotation.x
	var animation_player := player.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_check(animation_player != null, "Player animation player is available")
	if animation_player != null:
		var walk_animation: StringName = player.call("_resolve_animation_name", &"Walk_loop")
		var run_animation: StringName = player.call("_resolve_animation_name", &"Run_loop")
		_check(walk_animation != StringName(), "Walk animation resolves")
		_check(run_animation != StringName(), "Run animation resolves")
		_check(run_animation != walk_animation, "Sprint uses a distinct run animation")
	for actor_path: NodePath in [NodePath("Officer"), NodePath("SecurityGuard"), NodePath("TestPlayer")]:
		var actor := room.get_node(actor_path)
		if actor_path == NodePath("TestPlayer"):
			_check(actor is CharacterBody3D, "%s has a solid collision body" % actor_path)
			if actor is CharacterBody3D:
				_check((actor as CharacterBody3D).collision_layer == 1, "%s uses world collision layer" % actor_path)
		else:
			var collision_body := actor.get_node_or_null("CollisionBody") as StaticBody3D
			_check(collision_body != null, "%s has a solid collision body" % actor_path)
			if collision_body != null:
				_check(collision_body.collision_layer == 1, "%s uses world collision layer" % actor_path)
		var hitboxes := actor.get_node_or_null("DamageHitboxes")
		_check(hitboxes != null, "%s has damage hitboxes" % actor_path)
		_check(actor.has_method("apply_weapon_damage"), "%s accepts weapon damage" % actor_path)
		if actor_path != NodePath("TestPlayer"):
			_check(actor.has_method("_patrol_point"), "%s has bounded patrol behavior" % actor_path)
			var actor_animation := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
			var walk_animation: StringName = actor.call("_resolve_animation", &"Walk_loop")
			_check(actor_animation != null and walk_animation != StringName(),
				"%s has a resolvable walk animation" % actor_path)
			_check(actor_animation != null and not actor_animation.current_animation.is_empty(),
				"%s starts an animation" % actor_path)
			var patrol_speed: float = float(actor.get("patrol_speed"))
			_check(patrol_speed <= 0.8, "%s patrol speed is presentation-safe" % actor_path)
		if hitboxes != null:
			for hitbox: Node in hitboxes.get_children():
				_check(hitbox is DamageHitbox, "%s hitbox has damage metadata" % hitbox.name)
				if hitbox is DamageHitbox:
					_check((hitbox as Area3D).collision_layer == 2,
						"%s hitbox uses weapon layer" % hitbox.name)

	for action: StringName in [
		&"move_forward", &"move_back", &"move_left", &"move_right",
		&"sprint", &"jump", &"crouch", &"reset_position", &"interact"
	]:
		_check(InputMap.has_action(action), "Input action exists: %s" % action)
		_check(not InputMap.action_get_events(action).is_empty(), "Input action is bound: %s" % action)

	for frame in range(30):
		await physics_frame
	_check(player.is_on_floor(), "Player settles on the floor")
	_check(absf(player.position.y) < 0.1, "Player feet stay at floor level")
	player.set_physics_process(false)

	# Sweep the actual capsule across both sides of each doorway, not just its centre.
	for x: float in [-7.6, -6.5, -5.4, 4.7, 5.0, 5.3]:
		_check(not _blocked(player, Vector3(x, 0.02, 2.5), Vector3(0, 0, -3)),
			"Doorway is walkable at x=%.1f" % x)
		_check(not _blocked(player, Vector3(x, 0.02, -0.5), Vector3(0, 0, 3)),
			"Doorway return is walkable at x=%.1f" % x)

	for x: float in [-6.5, 5.0]:
		_check(_blocked(player, Vector3(x, 0.8, 2.5), Vector3(0, 0, -3)),
			"Lintel blocks a capsule raised above door clearance at x=%.1f" % x)

	_check(_blocked(player, Vector3(0, 0.02, 3), Vector3(0, 0, -4)), "Centre divider is solid")
	_check(_blocked(player, Vector3(-10.5, 0.02, 3), Vector3(-3, 0, 0)), "West perimeter is solid")
	_check(_blocked(player, Vector3(10.5, 0.02, 3), Vector3(3, 0, 0)), "East perimeter is solid")
	_check(_blocked(player, Vector3(0, 0.02, -8.5), Vector3(0, 0, -3)), "North perimeter is solid")
	_check(_blocked(player, Vector3(0, 0.02, 8.5), Vector3(0, 0, 3)), "South perimeter is solid")
	_check(_blocked(player, Vector3(0, 0.02, -4), Vector3(0, 0, -3)), "Safe body is solid")
	_check(_blocked(player, Vector3(-1.15, 0.02, -4.5), Vector3(0, 0, -3)), "Safe handle is solid")
	_check(_blocked(player, Vector3(-3.5, 0.02, 0), Vector3(0, 0, -4)), "Display plinth is solid")
	_check(not _blocked(player, Vector3(-6.5, 0.02, 5.4), Vector3(0, 0, -10.6)),
		"Wide route stays clear through the showroom")
	_check(not _blocked(player, Vector3(5, 0.02, 4.6), Vector3(0, 0, -7.8)),
		"Narrow route stays clear through the showroom")

	player.position = Vector3(8, 3, -4)
	player.rotation.y = 1.5
	player.velocity = Vector3(2, 1, 3)
	player.get_node("Camera3D").rotation.x = 0.5
	player.call("reset_to_spawn")
	_check(player.global_transform.is_equal_approx(spawn), "Reset restores the spawn transform")
	_check(player.velocity.is_zero_approx(), "Reset clears velocity")
	_check(is_equal_approx(player.get_node("Camera3D").rotation.x, spawn_camera_pitch), "Reset restores camera pitch")

	print("Greybox smoke check: %s" % ("PASS" if _failures == 0 else "%d FAILURES" % _failures))
	quit(0 if _failures == 0 else 1)


func _blocked(player: CharacterBody3D, origin: Vector3, motion: Vector3) -> bool:
	return player.test_move(Transform3D(Basis.IDENTITY, origin), motion)


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		_failures += 1
		push_error("FAIL: " + description)
