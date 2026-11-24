extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var player := (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
	player.maximum_health = 120.0
	world.add_child(player)
	player.set_physics_process(false)
	await process_frame
	var feedback: CanvasLayer = player._damage_feedback
	var hud := player.get_node("QuickBar")
	var health: Control = hud._health_readout
	assert(health._health == 120 and health._fraction == 1.0, "The HUD shows full configured health on spawn")
	assert(health.mouse_filter == Control.MOUSE_FILTER_IGNORE, "The health HUD leaves input available")
	assert(not health.get_global_rect().intersects(hud._bar.get_global_rect()), "Health has its own space beside equipment")
	assert(feedback._shade.size.is_equal_approx(root.get_visible_rect().size), "Damage overlay covers the viewport")
	assert(feedback._shade.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Damage overlay leaves input available")
	player.apply_weapon_damage(20.0, "upper_torso")
	assert(health._health == 100 and is_equal_approx(health._fraction, 100.0 / 120.0),
		"The number and meter immediately reflect damage")
	assert(health._trail > health._fraction, "Damage leaves a brief trail on the meter")
	assert(feedback._strength >= 0.8, "Getting shot produces a strong red flash")
	assert(feedback._shade.material.get_shader_parameter("strength") >= 0.8, "Flash reaches the shader immediately")
	for frame: int in 30:
		await process_frame
	assert(feedback._strength > 0.3, "Hit feedback remains visible long enough to notice")
	assert(is_equal_approx(health._trail, health._fraction), "The damage trail settles to current health")
	player.apply_weapon_damage(10.0, "upper_torso")
	assert(feedback._strength > 0.8, "Another hit refreshes the red flash")
	for frame: int in 110:
		await process_frame
	assert(feedback._strength == 0.0, "Damage feedback fades away")
	player.apply_weapon_damage(10.0, "upper_torso")
	player.apply_weapon_damage(61.0, "upper_torso")
	assert(health._health == 19 and health._fraction < 0.25, "The HUD tracks critical health")
	player.apply_weapon_damage(19.0, "upper_torso")
	assert(health._health == 0 and health._fraction == 0.0, "The HUD reads zero on death")
	player.restart_for_round(Transform3D.IDENTITY)
	assert(feedback._strength == 0.0 and feedback._shade.material.get_shader_parameter("strength") == 0.0, "Restart immediately clears screen redness")
	assert(health._health == 120 and health._fraction == 1.0 and health._trail == 1.0,
		"Restart immediately restores the full health readout")
	print("Damage feedback smoke: PASS")
	quit()
