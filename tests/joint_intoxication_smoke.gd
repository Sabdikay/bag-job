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
	var effect: CanvasLayer = player._joint_effect
	player._start_taunt(4, SmokingVisual.PINNED)
	for frame: int in 100:
		await process_frame
	assert(effect.level == 0.0, "Cigar smoking does not cause the joint effect")
	player._start_taunt(3, SmokingVisual.MOUTH)
	for frame: int in 45:
		await process_frame
	assert(effect.level == 0.0, "A draw requires time at the mouth")
	for frame: int in 40:
		await process_frame
	assert(effect.level > 0.10 and effect._screen.visible, "Smoking a joint starts the local visual effect")
	var first_draw: float = effect.level
	player._start_taunt(3, SmokingVisual.PINNED)
	for frame: int in 250:
		await process_frame
	assert(effect.level > first_draw, "Continued smoking stacks the effect")
	assert(effect.layer < player._damage_feedback.layer, "Damage feedback stays above intoxication")
	assert(effect._screen.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Effect leaves controls available")
	player._start_taunt(3, SmokingVisual.HAND)
	var before_rest: float = effect.level
	for frame: int in 180:
		await process_frame
	assert(effect.level < before_rest and effect.level > 0.0, "Taking it out stops accumulation and allows gradual recovery")
	player._start_taunt(4, SmokingVisual.MOUTH)
	var before_cigar: float = effect.level
	for frame: int in 100:
		await process_frame
	assert(effect.level < before_cigar, "Switching to cigar does not increase or instantly erase the effect")
	effect.set_process(false)
	for step: int in 3600:
		effect.advance(1.0 / 60.0, true)
	assert(effect.level > 0.9 and effect.level <= 1.0, "Heavy smoking has a bounded maximum")
	for step: int in 5100:
		effect.advance(1.0 / 60.0, false)
	assert(effect.level == 0.0, "The effect eventually wears off fully")
	effect.advance(2.0, true)
	player.restart_for_round(Transform3D.IDENTITY)
	assert(effect.level == 0.0 and not effect._screen.visible, "Restart clears the effect immediately")
	effect.advance(2.0, true)
	player.apply_weapon_damage(1000, "head")
	assert(effect.level == 0.0, "Death clears intoxication")
	print("Joint intoxication smoke: PASS")
	quit()
