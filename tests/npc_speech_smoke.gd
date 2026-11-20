extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/npc_speech_smoke.gd

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	var population := current_scene.get_node("Population")
	for frame: int in 900:
		await physics_frame
		if population.ready_to_live:
			break
	_check(population.ready_to_live, "Auirel population starts")
	if not population.ready_to_live:
		quit(1)
		return
	population.set_physics_process(false)
	for actor: AuirelAmbientActor in population.actors.values():
		actor.mode = &"greet"
		actor._remaining = 10000.0
		actor._moving = false
		actor._play(&"Idle")
	for actor: AuirelAmbientActor in population.actors.values():
		var mouth: Node = actor._speech_mouth
		_check(not mouth._bindings.is_empty(), "%s has a fitted speech morph" % actor.role)
		for binding: Dictionary in mouth._bindings:
			var original := binding.original as ArrayMesh
			var modified := binding.private as ArrayMesh
			var instance := binding.instance as MeshInstance3D
			_check(original.get_blend_shape_count() == 0 and modified.get_blend_shape_count() == 1,
				"%s keeps the imported mesh unchanged" % actor.role)
			var mouth_moved := false
			var other_surfaces_unchanged := true
			var skin_unchanged := true
			for surface: int in original.get_surface_count():
				var base := original.surface_get_arrays(surface)
				var rebuilt := modified.surface_get_arrays(surface)
				var target: Array = modified.surface_get_blend_shape_arrays(surface)[0]
				var material := original.surface_get_material(surface)
				var facial := material.resource_name in ["M_MouthLine", "M_Lips"]
				if facial:
					mouth_moved = mouth_moved or base[Mesh.ARRAY_VERTEX] != target[Mesh.ARRAY_VERTEX]
				else:
					other_surfaces_unchanged = other_surfaces_unchanged and base[Mesh.ARRAY_VERTEX] == target[Mesh.ARRAY_VERTEX]
				skin_unchanged = skin_unchanged and base[Mesh.ARRAY_BONES] == rebuilt[Mesh.ARRAY_BONES]
				skin_unchanged = skin_unchanged and modified.surface_get_material(surface) == material
			_check(mouth_moved and other_surfaces_unchanged and skin_unchanged,
				"%s changes mouth/lips while preserving skin, other facial surfaces and materials" % actor.role)
			_check(instance.get_blend_shape_value(0) == 0.0, "%s starts with the original closed mouth" % actor.role)
		actor.say("Hello, welcome to the jewelry store!", 1.6)
		var minimum := 1.0
		var maximum := 0.0
		for frame: int in 85:
			await physics_frame
			minimum = minf(minimum, mouth.amount)
			maximum = maxf(maximum, mouth.amount)
		_check(maximum > 0.3 and maximum - minimum > 0.2 and actor._speech.visible,
			"%s mouth opens and closes during its actual dialogue" % actor.role)
		await _frames(35)
		_check(not mouth.speaking and mouth.amount == 0 and not actor._speech.visible,
			"%s returns to its original face after dialogue expires" % actor.role)
		actor.say("Wait...", 2.0)
		await _frames(8)
		actor.say("Hi!", 0.25)
		await _frames(35)
		_check(not mouth.speaking and mouth.amount == 0, "%s replaces an interrupted line cleanly" % actor.role)
		actor.say("...   ...", 0.5)
		await _frames(15)
		_check(mouth.amount == 0, "%s keeps its mouth still during punctuation pauses" % actor.role)
		actor._stop_speaking()
	var guard := population.actors[&"security"] as AuirelAmbientActor
	guard.say("Everything in order?", 3)
	await _frames(12)
	guard.persona.knockout()
	await _frames(2)
	_check(not guard._speech_mouth.speaking and guard._speech_mouth.amount == 0 and not guard._speech.visible,
		"Knockout immediately stops speaking and restores the mouth")
	guard.persona.recover()
	await _frames(3)
	guard.say("All clear.", 0.5)
	var recovered_opening := 0.0
	for frame: int in 24:
		await physics_frame
		recovered_opening = maxf(recovered_opening, guard._speech_mouth.amount)
	_check(recovered_opening > 0.2, "Recovered NPC can speak again")
	var boss := population.actors[&"boss"] as AuirelAmbientActor
	_check(boss.persona.get_node("MouthCigar")._prop.smoke.emitting, "Seated speech preserves the boss's cigar and smoke")
	boss.say("Stay out of trouble.", 3)
	await _frames(12)
	boss.apply_weapon_damage(1000, "head")
	await _frames(3)
	_check(boss._speech_mouth.amount == 0 and not boss._speech.visible and boss.persona.get_node("Ragdoll").is_active(),
		"Death stops speech without interfering with the physical corpse")
	boss.say("Cannot speak", 3)
	_check(not boss._speech_mouth.speaking and not boss._speech.visible, "Dead NPC cannot start another line")
	print("NPC speech smoke: %d failures" % _failures)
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
