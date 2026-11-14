extends SceneTree

var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var lab := (load("res://scenes/guard_combat_lab.tscn") as PackedScene).instantiate()
	root.add_child(lab)
	current_scene = lab
	for frame in range(30):
		await physics_frame
	for guard: CharacterBody3D in lab.guards:
		guard.set_physics_process(false)
		var skeleton: Skeleton3D = guard._body_aim.get_skeleton()
		guard._animation.pause()
		skeleton.reset_bone_poses()
		var lengths: Dictionary = {}
		for index in skeleton.get_bone_count():
			lengths[index] = skeleton.get_bone_pose_position(index).length()
		guard._body_aim.set("crouch_weight", 1.0)
		guard._body_aim.aim_direction = Vector3(0.2, 0.6, 1).normalized()
		for frame in range(10):
			await process_frame
		guard.persona.apply_weapon_damage(1000.0, "torso")
		# Keep the actual AI death transition active: it disables the modifier.
		guard.set_physics_process(true)
		for frame in range(180):
			await physics_frame
			for index in skeleton.get_bone_count():
				var length := skeleton.get_bone_pose_position(index).length()
				if length > float(lengths[index]) + 0.12:
					push_error("%s stretched %s: %s -> %s" % [guard.name, skeleton.get_bone_name(index), lengths[index], length])
					failures += 1
					break
		print(guard.name, " corpse head: ", skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin)
		var ragdoll := guard.persona.get_node("Ragdoll") as HumanoidRagdoll
		var head: PhysicalBone3D = ragdoll._bone_bodies[skeleton.find_bone("Head")]
		if head.global_position.y > 0.9 or head.global_position.y < -0.1:
			push_error("Corpse did not settle on the floor")
			failures += 1
		if DisplayServer.get_name() != "headless":
			var camera := Camera3D.new()
			lab.add_child(camera)
			camera.global_position = head.global_position + Vector3(1.5, 2.0, 2.0)
			camera.look_at(head.global_position)
			camera.current = true
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/bag-corpse-%s.png" % guard.name)
			camera.queue_free()
	print("Guard death failures: ", failures)
	lab.queue_free()
	await process_frame
	quit(1 if failures else 0)
