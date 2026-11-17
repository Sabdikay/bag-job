extends SceneTree
var failures: int = 0
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	var lab: Node3D = (load("res://scenes/guard_combat_lab.tscn") as PackedScene).instantiate()
	root.add_child(lab)
	current_scene = lab
	for frame in range(5):
		await process_frame
	for guard: CharacterBody3D in lab.guards:
		guard.set_physics_process(false)
		var modifier := guard.get("_body_aim") as SkeletonModifier3D
		var skeleton := modifier.get_skeleton()
		for cycle in range(12):
			skeleton.reset_bone_poses()
			var hips := skeleton.find_bone("Hips")
			var pelvis := skeleton.get_bone_global_pose(hips).origin
			var feet: Dictionary = {}
			for side: String in ["Left", "Right"]:
				feet[side] = skeleton.get_bone_global_pose(skeleton.find_bone(side + "Foot"))
			modifier.set("crouch_weight", 1.0)
			modifier.call("_apply_guard_pose", 0.0)
			var drop := pelvis.y - skeleton.get_bone_global_pose(hips).origin.y
			_check(absf(drop - 0.32) < 0.005, "%s pelvis drop cycle %d" % [guard.name, cycle])
			for side: String in feet:
				var foot := skeleton.get_bone_global_pose(skeleton.find_bone(side + "Foot"))
				var goal: Transform3D = feet[side]
				_check(foot.origin.distance_to(goal.origin) < 0.01, "%s %s foot stays planted" % [guard.name, side])
				_check(foot.basis.is_equal_approx(goal.basis), "%s %s foot orientation preserved" % [guard.name, side])
	print("Guard pose failures: ", failures)
	lab.queue_free()
	await process_frame
	quit(1 if failures else 0)
func _check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
