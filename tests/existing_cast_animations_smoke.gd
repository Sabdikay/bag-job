extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var expected := {
		"bouncer": ["Idle", "GuardStance", "StopGesture", "Walk"],
		"security_guard": ["Idle", "IdleRadio", "RadioTalk", "Walk", "WalkRadio"],
		"sales_assistant": ["Idle", "IdleElegant", "Walk", "CheckoutTyping", "PresentRingBox", "Welcome", "Wave", "HairTuck", "Giggle", "ClapDelighted"],
	}
	var total := 0
	for persona: String in expected:
		var actor := (load("res://scenes/characters/%s.tscn" % persona) as PackedScene).instantiate() as Node3D
		world.add_child(actor)
		var animator: AnimationPlayer = actor._animation_player
		var skeleton := (actor.get_node("DamageHitboxes") as HumanoidHitboxController).get_skeleton()
		assert(actor.preview_clips.size() == expected[persona].size(), "Every packaged clip is available")
		var radio := actor.find_child("Prop_Radio", true, false) as Node3D
		if persona == "security_guard":
			assert(radio != null, "Security radio attachment is present")
		for clip: String in expected[persona]:
			var origin := actor.position
			assert(actor.play_animation(StringName(clip)))
			animator.advance(0.2)
			for frame: int in 3:
				await process_frame
			assert(actor.position.is_equal_approx(origin), "Preview pauses patrol motion")
			assert(String(animator.current_animation).trim_suffix("_runtime") == clip, "Patrol does not overwrite the preview")
			var animation := animator.get_animation(animator.current_animation)
			for fraction: float in [0.0, 0.5, 0.95]:
				var sample := animation.length * fraction
				animator.seek(sample, true)
				for track: int in animation.get_track_count():
					var path := animation.track_get_path(track)
					assert(animator.get_node(animator.root_node).get_node_or_null(NodePath(path.get_concatenated_names())) != null, "Animation binds to the rig")
					if animation.track_get_type(track) == Animation.TYPE_SCALE_3D and path.get_subname_count() > 0 and path.get_subname(0) == &"RingBox":
						assert(skeleton.get_bone_pose_scale(skeleton.find_bone("RingBox")).is_equal_approx(animation.scale_track_interpolate(track, sample)), "Ring box follows authored visibility")
			if radio != null:
				assert(radio.visible == (clip in ["IdleRadio", "WalkRadio", "RadioTalk"]), "Radio appears only with radio poses")
			if animation.loop_mode == Animation.LOOP_NONE:
				animator.advance(animation.length + 0.3)
				await process_frame
				assert(String(animator.current_animation).begins_with("Walk" if actor.patrol_enabled else "Idle"), "One-shot restores normal behavior")
			total += 1
			print("PASS: " + persona + " / " + clip)
		actor.reset_for_round(Transform3D.IDENTITY)
		assert(not actor._preview_active, "Restart cancels preview")
		assert(actor.get_node("CollisionBody").interact(null), "Body collider exposes animation interaction")
		actor.reset_for_round(Transform3D.IDENTITY)
		if actor.patrol_enabled:
			for frame: int in 30:
				await process_frame
			assert(actor.position.length() > 0.1, "Normal patrol resumes after restart")
		actor.queue_free()
		await process_frame
	assert(total == 19)
	print("Existing cast animations smoke: PASS (19 clips)")
	quit()
