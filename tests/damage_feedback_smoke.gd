extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var player := (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
	world.add_child(player)
	player.set_physics_process(false)
	await process_frame
	var feedback: CanvasLayer = player._damage_feedback
	assert(feedback._shade.size.is_equal_approx(root.get_visible_rect().size), "Damage overlay covers the viewport")
	assert(feedback._shade.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Damage overlay leaves input available")
	player.apply_weapon_damage(20.0, "upper_torso")
	assert(feedback._strength >= 0.8, "Getting shot produces a strong red flash")
	assert(feedback._shade.material.get_shader_parameter("strength") >= 0.8, "Flash reaches the shader immediately")
	for frame: int in 30:
		await process_frame
	assert(feedback._strength > 0.3, "Hit feedback remains visible long enough to notice")
	player.apply_weapon_damage(10.0, "upper_torso")
	assert(feedback._strength > 0.8, "Another hit refreshes the red flash")
	for frame: int in 110:
		await process_frame
	assert(feedback._strength == 0.0, "Damage feedback fades away")
	player.apply_weapon_damage(10.0, "upper_torso")
	player.restart_for_round(Transform3D.IDENTITY)
	assert(feedback._strength == 0.0 and feedback._shade.material.get_shader_parameter("strength") == 0.0, "Restart immediately clears screen redness")
	print("Damage feedback smoke: PASS")
	quit()
