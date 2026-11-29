extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/auirel_ragdoll_smoke.gd.

const TILE_HEIGHT := 0.1608
const SHOT_SPOT := Vector3(-3.8, TILE_HEIGHT, -12.0)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(2861)
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	var population := current_scene.get_node("Population") as Node3D
	await population.population_ready
	var corpses: Array[HumanoidRagdoll] = []
	var failed := false
	for role: StringName in [&"assistant", &"salesman"]:
		var actor: AuirelAmbientActor = population.actors[role]
		actor.set_physics_process(false)
		actor.global_position = SHOT_SPOT
		actor.rotation.y = 0.6
		for frame in 3:
			await physics_frame
		var ragdoll := actor.persona.get_node("Ragdoll") as HumanoidRagdoll
		actor.apply_weapon_damage(1000.0, "head")
		ragdoll.apply_shot_impulse.call_deferred(ragdoll._skeleton.find_bone("Head"), Vector3(0.2, -0.2, -1.95))
		corpses.append(ragdoll)
		# The second actor falls where the first body has already settled.
		var max_stretch := 0.0
		for frame in 180:
			await physics_frame
			for corpse in corpses:
				max_stretch = maxf(max_stretch, _joint_stretch(corpse))
		for corpse in corpses:
			var chest: PhysicalBone3D = corpse._bone_bodies[corpse._skeleton.find_bone("UpperChest")]
			if chest.global_position.y > TILE_HEIGHT + 0.6:
				push_error("%s: torso stayed upright after the shot" % role)
				failed = true
			for body in corpse._bodies:
				if not body.is_simulating_physics() or body.global_position.y < TILE_HEIGHT - 0.01:
					push_error("%s: %s failed to settle above the shop floor" % [role, body.name])
					failed = true
		if max_stretch > 0.12:
			push_error("%s: joint stretched by %.3f m during the fall" % [role, max_stretch])
			failed = true
	current_scene.queue_free()
	await process_frame
	print("Auirel ragdoll smoke: %s" % ("FAIL" if failed else "PASS"))
	quit(1 if failed else 0)


func _joint_stretch(corpse: HumanoidRagdoll) -> float:
	var skeleton := corpse._skeleton
	var largest := 0.0
	for body in corpse._bodies:
		var index := body.get_bone_id()
		var parent := skeleton.get_bone_parent(index)
		while parent >= 0 and not corpse._bone_bodies.has(parent):
			parent = skeleton.get_bone_parent(parent)
		if parent >= 0:
			var rest := skeleton.get_bone_global_rest(index).origin.distance_to(skeleton.get_bone_global_rest(parent).origin)
			var actual := corpse.get_bone_pose(index).origin.distance_to(corpse.get_bone_pose(parent).origin)
			largest = maxf(largest, absf(actual - rest))
	return largest
