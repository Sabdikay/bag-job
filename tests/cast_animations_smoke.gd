extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var cast := {"jewelry_salesman": 7, "mafia_boss": 7, "regular_citizen": 8, "street_dealer": 7, "regular_citizen_2": 9}
	var total := 0
	for persona: String in cast:
		var actor := (load("res://scenes/characters/%s.tscn" % persona) as PackedScene).instantiate() as Node3D
		world.add_child(actor)
		var animator: AnimationPlayer = actor._animation_player
		var controller := actor.get_node("DamageHitboxes") as HumanoidHitboxController
		var skeleton := controller.get_skeleton()
		assert(actor.preview_clips.size() == cast[persona], "Every packaged animation is available")
		for clip: StringName in actor.preview_clips:
			assert(actor.play_animation(clip))
			animator.advance(0.2)
			var animation := animator.get_animation(animator.current_animation)
			for fraction: float in [0.0, 0.5, 0.95]:
				var sample := animation.length * fraction
				animator.seek(sample, true)
				for track: int in animation.get_track_count():
					var path := animation.track_get_path(track)
					assert(animator.get_node(animator.root_node).get_node_or_null(NodePath(path.get_concatenated_names())) != null, "Animation track binds to the imported model")
					if animation.track_get_type(track) == Animation.TYPE_SCALE_3D and path.get_subname_count() > 0:
						var bone_name := path.get_subname(0)
						if String(bone_name).begins_with("Prop"):
							var bone := skeleton.find_bone(bone_name)
							assert(skeleton.get_bone_pose_scale(bone).is_equal_approx(animation.scale_track_interpolate(track, sample)), "Authored prop visibility follows the clip")
			if animation.loop_mode == Animation.LOOP_NONE:
				animator.advance(animation.length + 0.3)
				await process_frame
				assert(String(animator.current_animation).begins_with("Idle"), "One-shot gesture returns to idle")
			total += 1
			print("PASS: " + persona + " / " + String(clip))
		var body := actor.get_node("CollisionBody")
		assert(body.interact(null), "E interaction cycles animations")
		actor.apply_weapon_damage(1000, "head")
		assert(not body.interact(null), "Dead actors cannot cycle animations")
		actor.reset_for_round(Transform3D.IDENTITY)
		assert(not actor.is_dead() and String(animator.current_animation).begins_with("Idle"), "Restart restores idle actor")
		actor.queue_free()
		await process_frame
	assert(change_scene_to_file("res://scenes/greybox_test_room.tscn") == OK)
	await scene_changed
	for frame: int in 4:
		await process_frame
	var room := current_scene as NetworkWorld
	var player := room.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	player.set_process(false)
	for actor_name: String in ["JewelrySalesman", "MafiaBoss", "RegularCitizen", "StreetDealer", "RegularCitizen2"]:
		var actor := room.get_node(actor_name) as Node3D
		var spawn := actor.position
		player.position = spawn + Vector3(-1.4 if spawn.x > 0 else 1.4, 0.05, 0)
		player.camera.look_at(actor.global_position + Vector3.UP * 0.95)
		await physics_frame
		player._request_interaction()
		assert(actor._preview_index == 1, "Normal player interaction reaches " + actor_name)
		actor.position += Vector3(0, 0, 0.5)
	assert(room.restart_round())
	for frame: int in 3:
		await process_frame
	for actor_name: String in ["JewelrySalesman", "MafiaBoss", "RegularCitizen", "StreetDealer", "RegularCitizen2"]:
		assert(room.get_node(actor_name)._preview_index == 0, "Room restart clears preview selection")
	assert(total == 38)
	print("Cast animations smoke: PASS (38 clips)")
	quit()
