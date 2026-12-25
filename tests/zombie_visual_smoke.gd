extends SceneTree

# Usage: godot --headless --script res://tests/zombie_visual_smoke.gd -- zombie_walter
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func as_vec(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


func check_geometry(model: Node3D, skeleton: Skeleton3D, expected: Dictionary) -> void:
	var found_meshes := {}
	var found_materials := {}
	var bounds := AABB()
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		found_meshes[String(node.name)] = true
		check(node.is_visible_in_tree(), "%s is hidden" % node.name)
		check(node.get_node_or_null(node.skeleton) == skeleton, "%s has no skeleton" % node.name)
		check(node.skin != null and node.skin.get_bind_count() == skeleton.get_bone_count(), "%s skin binds" % node.name)
		var box := node.global_transform * node.get_aabb()
		bounds = box if not bounds.has_volume() else bounds.merge(box)
		for surface in node.mesh.get_surface_count():
			var mat := node.get_active_material(surface) as BaseMaterial3D
			check(mat != null, "%s lost its surface material" % node.name)
			if not mat or found_materials.has(mat.resource_name):
				continue
			found_materials[mat.resource_name] = true
			check(expected.materials.has(mat.resource_name), "Unexpected material: " + mat.resource_name)
			for slot: String in expected.materials.get(mat.resource_name, {}):
				var texture := mat.get(slot + "_texture") as Texture2D
				var size: Array = expected.materials[mat.resource_name][slot]
				check(texture != null and texture.get_size() == Vector2(size[0], size[1]), "%s.%s texture" % [mat.resource_name, slot])
	for m: String in expected.mesh_names:
		check(found_meshes.has(m), "Missing mesh: " + m)
	check(found_meshes.size() == expected.mesh_names.size(), "Unexpected mesh count")
	check(found_materials.size() == expected.materials.size(), "Unexpected material count")
	for m: String in expected.materials:
		check(found_materials.has(m), "Missing material: " + m)
	check(bounds.position.distance_to(as_vec(expected.lo)) < 0.003, "Rest bounds minimum: %s" % bounds.position)
	check(bounds.end.distance_to(as_vec(expected.hi)) < 0.003, "Rest bounds maximum: %s" % bounds.end)


func check_animation(player: AnimationPlayer, skeleton: Skeleton3D, clips: Dictionary) -> void:
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	check(not player.is_playing(), "Visual scene autoplays a clip")
	check(player.get_animation_list().size() == clips.size(), "Unexpected clip count")
	for source_name: String in clips:
		var name := source_name.trim_suffix("_loop")
		var anim := player.get_animation(name) if player.has_animation(name) else null
		check(anim != null, "Missing clip " + name)
		if not anim:
			continue
		check(absf(anim.length - float(clips[source_name])) < 0.002, "Duration: " + name)
		var mode := Animation.LOOP_LINEAR if source_name.ends_with("_loop") else Animation.LOOP_NONE
		check(anim.loop_mode == mode, "Loop mode: " + name)
		var clip_root := player.get_node(player.root_node)
		check(anim.get_track_count() > 0, "No tracks: " + name)
		for i in anim.get_track_count():
			var path := anim.track_get_path(i)
			check(clip_root.get_node_or_null(NodePath(path.get_concatenated_names())) == skeleton, "Unbound track: %s" % path)
			check(path.get_subname_count() == 1 and skeleton.find_bone(path.get_subname(0)) >= 0, "Unbound bone: %s" % path)
		player.play(name)
		player.seek(0, true)
		var initial: Array[Transform3D] = []
		for b in skeleton.get_bone_count():
			initial.append(skeleton.get_bone_pose(b))
		player.seek(anim.length * 0.5, true)
		var changed := false
		for b in skeleton.get_bone_count():
			var pose := skeleton.get_bone_pose(b)
			check(pose.is_finite(), "Non-finite pose: " + name)
			changed = changed or not pose.is_equal_approx(initial[b])
		check(changed, "No posed bones moved: " + name)
		player.stop()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_valid_identifier():
		printerr("Provide the character fixture name after --")
		quit(1)
		return
	var path := "res://tests/fixtures/zombie_visuals/%s.json" % args[0]
	if not FileAccess.file_exists(path):
		printerr("No fixture: " + path)
		quit(1)
		return
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var packed := load("res://" + String(expected.scene)) as PackedScene
	if not packed:
		quit(1)
		return
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	var model := scene.get_node_or_null("Model") as Node3D
	if not model:
		printerr("Missing Model")
		scene.free()
		quit(1)
		return
	check(scene.transform.is_equal_approx(Transform3D.IDENTITY) and model.transform.is_equal_approx(Transform3D.IDENTITY), "Unexpected root transform")
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	check(rigs.size() == 1 and players.size() == 1, "Expected one skeleton and one animation player")
	if rigs.size() == 1 and players.size() == 1:
		var skeleton := rigs[0] as Skeleton3D
		check(skeleton.get_bone_count() == expected.bones.size(), "Unexpected bone count")
		for bone: String in expected.bones:
			check(skeleton.find_bone(bone) >= 0, "Missing bone: " + bone)
		check_geometry(model, skeleton, expected)
		check_animation(players[0], skeleton, expected.clips)
	scene.free()
	print("%s visual: %d failure(s)" % [args[0], failures])
	quit(1 if failures else 0)
