extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/smoking_burn_smoke.gd

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	var player := current_scene.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	var settings := root.get_node("GameSettings")
	var original: int = settings.taunt_hands
	var visual: SmokingVisual = player._smoking_visual
	for kind: int in [3, 4]:
		player._clear_smoking()
		settings.taunt_hands = kind
		player._request_taunt()
		var limit := 7 if kind == 3 else 10
		_check(player._smoking_session.puffs == 1, "First draw consumes exactly one puff")
		player._request_taunt()
		_check(player._smoke_state == SmokingVisual.PINNED and player._smoking_session.puffs == 1,
			"Double F pins at the mouth without consuming a second puff")
		await _frames(50)
		var first_length: float = visual._view._length
		_check(visual._view.smoke.emitting and visual._view.is_visible_in_tree(), "Visible Auirel mouth prop emits smoke")
		_check(visual._view.get_node("Ember").material_override is ShaderMaterial,
			"Burning end uses textured ash and flickering coals")
		# Reproduce the missing-smoke bug: remove it while looking down, then look up.
		player._look_pitch = -0.9
		player.camera.rotation.x = -0.9
		await _frames(2)
		var exhaled_before := visual.exhale_count
		player._last_smoke_tap_ms = -1000
		player._request_taunt()
		await _frames(20)
		_check(visual._hand.smoke.emitting and not visual._view.visible, "Looking down shows one smoking hand prop")
		_check(visual.exhale_count > exhaled_before and visual._view_exhale.emitting,
			"Taking the joint/cigar out produces a mouth exhalation")
		player._look_pitch = 0
		player.camera.rotation.x = 0
		await _frames(2)
		_check(visual._view.visible and visual._view.smoke.emitting, "Looking forward restores camera smoke as well as the prop")
		var observer := Camera3D.new()
		current_scene.add_child(observer)
		observer.current = true
		await _frames(2)
		_check(not visual._view.visible, "Observer uses the world prop")
		player.camera.current = true
		await _frames(2)
		_check(visual._view.smoke.emitting, "Returning to the player camera restores emission")
		observer.queue_free()
		for puff: int in range(1, limit):
			await _frames(45)
			player._last_smoke_tap_ms = -1000
			player._request_taunt()
			await _frames(40)
			_check(player._smoking_session.puffs == puff + 1, "A new draw advances consumption")
			_check(visual._view._length < first_length, "Tobacco and ember shorten toward the mouth")
			_check(is_equal_approx(visual._view.burn_progress, visual._mouth.burn_progress)
				and is_equal_approx(visual._hand.burn_progress, visual._mouth.burn_progress),
				"Camera, hand and mouth copies share burn progress")
			if puff < limit - 1:
				player._last_smoke_tap_ms = -1000
				player._request_taunt()
		await _frames(75)
		_check(player._smoke_state == SmokingVisual.OFF and not visual._view.visible and not visual._mouth.visible and not visual._hand.visible,
			"The consumed joint/cigar disappears after its final puff")
		_check(not visual._view.smoke.emitting, "Finished tobacco stops tip smoke")
		player._last_smoke_tap_ms = -1000
		player._request_taunt()
		_check(player._smoking_session.puffs == 1 and visual._view.visible, "A later explicit F starts a fresh smoking item")
		player._clear_smoking()
		player._request_taunt()
		player._request_taunt()
		for frame: int in 2450:
			await physics_frame
			if player._smoke_state == SmokingVisual.OFF:
				break
		_check(player._smoking_session.puffs == limit and player._smoke_state == SmokingVisual.OFF,
			"Pinned automatic puffs also burn the item all the way down")
	player._clear_smoking()
	_check(visual._exhale_delay < 0 and not visual._view_exhale.emitting and visual.puffs_consumed == 0,
		"Reset clears burn state and pending mouth smoke")
	settings.taunt_hands = original
	print("Smoking burn smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
