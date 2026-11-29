extends SceneTree
## Godot --headless --fixed-fps 60 --path . --script res://tests/auirel_ragdoll_stability_smoke.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(1176)
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	var population := current_scene.get_node("Population") as Node3D
	var player := current_scene.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	player.set_process(false)
	player.position = Vector3(35, 0.144, 19)
	await population.population_ready
	await _frames(160)
	_check(population.actors[&"boss"]._seat.seated, "The boss starts seated at the desk")
	await _check_falls(population, [&"boss", &"security", &"salesman", &"assistant", &"bouncer", &"officer"])
	await _frames(660)
	_check(population.actors[&"elderly_man"]._seat.seated, "The elderly man starts on the street bench")
	await _check_falls(population, [&"elderly_man", &"office_worker", &"courier", &"jogger"])
	await _frames(660)
	await _check_falls(population, [&"citizen", &"citizen2", &"bouncer2", &"dealer", &"detective"])
	await _check_falls(population, [&"accountant_harold", &"accountant_nina", &"accountant_victor"])
	var parked_bodies := 0
	var total_bodies := 0
	var sleeping_hitboxes := 0
	for actor: AuirelAmbientActor in population.actors.values():
		var ragdoll := actor.persona.get_node("Ragdoll") as HumanoidRagdoll
		total_bodies += ragdoll._bodies.size()
		for body: PhysicalBone3D in ragdoll._bodies:
			if PhysicsServer3D.body_get_mode(body.get_rid()) == PhysicsServer3D.BODY_MODE_STATIC:
				parked_bodies += 1
		if not ragdoll._controller.is_processing() and not ragdoll._controller.is_physics_processing():
			sleeping_hitboxes += 1
	_check(parked_bodies == total_bodies and sleeping_hitboxes == population.actors.size(),
		"All %d corpse bones leave the dynamic solver and all %d stop ticking hitboxes" % [total_bodies, sleeping_hitboxes])
	print("Auirel ragdoll stability smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_falls(population: Node3D, roles: Array[StringName]) -> void:
	var ragdolls: Array[HumanoidRagdoll] = []
	var raised := PackedFloat32Array()
	var starts := PackedVector3Array()
	var travelled := PackedFloat32Array()
	var turns := PackedFloat32Array()
	var previous: Dictionary[PhysicalBone3D, Quaternion] = {}
	for role: StringName in roles:
		var actor := population.actors[role] as AuirelAmbientActor
		var ragdoll := actor.persona.get_node("Ragdoll") as HumanoidRagdoll
		var pelvis := ragdoll._bodies[0]
		var origin := ragdoll._skeleton.global_transform * ragdoll.get_bone_pose(pelvis.get_bone_id()) * pelvis.body_offset
		ragdolls.append(ragdoll)
		starts.append(origin.origin)
		raised.append(0.0)
		travelled.append(0.0)
		turns.append(0.0)
		actor.persona.apply_weapon_damage(1000.0, "head")
		ragdoll.apply_shot_impulse.call_deferred(ragdoll._head.get_bone_id(), Vector3(0.33, 3.0, 1.95))
	for frame: int in 600:
		await physics_frame
		for index: int in ragdolls.size():
			var ragdoll := ragdolls[index]
			var offset := ragdoll._bodies[0].global_position - starts[index]
			raised[index] = maxf(raised[index], offset.y)
			travelled[index] = maxf(travelled[index], Vector2(offset.x, offset.z).length())
			if ragdoll.is_active() and not ragdoll._parked:
				for body: PhysicalBone3D in ragdoll._bodies:
					var orientation := body.global_basis.orthonormalized().get_rotation_quaternion()
					var last: Quaternion = previous.get(body, orientation)
					turns[index] = maxf(turns[index], rad_to_deg(last.angle_to(orientation)))
					previous[body] = orientation
	for index: int in ragdolls.size():
		var ragdoll := ragdolls[index]
		_check(ragdoll._parked and raised[index] < 0.28 and travelled[index] < 1.65,
			"%s settles without launching (rise %.2f m, sideways travel %.2f m)" % [roles[index], raised[index], travelled[index]])
		_check(turns[index] < 32.0, "%s avoids sudden limb flips (%.1f° maximum per step)" % [roles[index], turns[index]])
		var pose := ragdoll._head.global_transform
		ragdoll.apply_shot_impulse(ragdoll._head.get_bone_id(), Vector3(0, 4, 3))
		await physics_frame
		_check(ragdoll._parked and ragdoll._head.global_transform.is_equal_approx(pose),
			"%s stays at rest when hit again" % roles[index])


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
