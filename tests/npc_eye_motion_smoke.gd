extends SceneTree
## Run with: godot --headless --fixed-fps 60 --path . --script res://tests/npc_eye_motion_smoke.gd

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: %s" % description)
	else:
		push_error("FAIL: %s" % description)
		_failures += 1


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	for persona: String in ["officer", "security_guard"]:
		var npc := (load("res://scenes/characters/%s.tscn" % persona) as PackedScene).instantiate() as Node3D
		world.add_child(npc)
		var skeleton := (npc.get_node("DamageHitboxes") as HumanoidHitboxController).get_skeleton()
		var eyes := skeleton.get_node_or_null("EyeMotion") as NPCEyeMotion
		_check(eyes != null, persona + " has eye motion")
		if eyes == null:
			npc.queue_free()
			continue
		_check(eyes.overlay_enabled and eyes._tracks.size() == 2, persona + " layers both authored eye tracks while walking")
		var rotations: Dictionary = {}
		for bone_name: String in ["LeftEye", "RightEye"]:
			rotations[skeleton.find_bone(bone_name)] = []
		skeleton.skeleton_updated.connect(func() -> void:
			for bone_index: int in rotations:
				(rotations[bone_index] as Array).append(skeleton.get_bone_pose_rotation(bone_index))
		)
		for frame: int in 90:
			await physics_frame
		for bone_index: int in rotations:
			var samples := rotations[bone_index] as Array
			var changed := false
			if not samples.is_empty():
				var first := samples[0] as Quaternion
				for sample: Quaternion in samples:
					if first.angle_to(sample) > 0.01:
						changed = true
						break
			_check(changed, persona + " %s visibly changes rotation during patrol" % skeleton.get_bone_name(bone_index))
		npc.apply_weapon_damage(1000.0, "head")
		await physics_frame
		_check(not eyes.overlay_enabled, persona + " eye overlay stops on death")
		npc.reset_for_round(Transform3D.IDENTITY)
		await physics_frame
		_check(eyes.overlay_enabled, persona + " eye overlay resumes on restart")
		npc.queue_free()
		await physics_frame
	if _failures == 0:
		print("NPC Eye Motion Smoke Check: ALL TESTS PASSED")
	quit(0 if _failures == 0 else 1)
