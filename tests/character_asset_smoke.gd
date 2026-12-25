extends SceneTree
## Checks only the opt-in character assets; each contributor fixture is self-contained.

const FIXTURES := "res://tests/fixtures/character_models"

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _run() -> void:
	var count := 0
	for file in DirAccess.get_files_at(FIXTURES):
		if not file.ends_with(".json"):
			continue
		var spec = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES.path_join(file)))
		if not spec is Dictionary:
			check(false, "Invalid fixture: " + file)
			continue
		check_character(spec)
		count += 1
	check(count > 0, "No character models exercised")
	print("Character asset smoke: %d case(s), %d failure(s)" % [count, failures])
	quit(1 if failures else 0)

func check_character(spec: Dictionary) -> void:
	var scene := load(spec.scene) as PackedScene
	if not scene:
		check(false, "Missing character: " + str(spec.scene))
		return
	var actor := scene.instantiate() as Node3D
	root.add_child(actor)
	var player := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var rigs := actor.find_children("*", "Skeleton3D", true, false)
	check(not actor.get_script() and actor.transform.is_equal_approx(Transform3D.IDENTITY), "Character must be passive at unit scale/origin")
	check(actor.find_children("*", "CollisionObject3D", true, false).is_empty(), "Character must not register gameplay collisions")
	check(actor.find_children("*", "Camera3D", true, false).is_empty(), "Review camera leaked into reusable character")
	if not player or rigs.size() != 1:
		check(false, "Expected an AnimationPlayer and one Skeleton3D")
		actor.free()
		return
	var skeleton := rigs[0] as Skeleton3D
	check(skeleton.get_bone_count() == int(spec.bones), "Unexpected bone count")
	var models := actor.find_children("*", "MeshInstance3D", true, false)
	check(models.size() == int(spec.meshes), "Unexpected skinned mesh count")
	for child in models:
		var mi := child as MeshInstance3D
		check(mi.get_node_or_null(mi.skeleton) == skeleton and mi.skin and mi.skin.get_bind_count() == int(spec.bones), "%s skin/skeleton binding" % mi.name)
		if mi.skin:
			for i in mi.skin.get_bind_count():
				check(skeleton.find_bone(mi.skin.get_bind_name(i)) >= 0, "Unresolved bind in %s" % mi.name)
	check_textures(actor, int(spec.textures))
	var expected := PackedStringArray(spec.clips)
	check(player.get_animation_list() == expected, "Animation names differ for " + actor.name)
	for name in expected:
		if not player.has_animation(name):
			continue
		var animation := player.get_animation(name)
		check(animation.length > 0 and animation.get_track_count() > 0, "Empty clip: " + name)
		var anim_root := player.get_node(player.root_node)
		for i in animation.get_track_count():
			var target := animation.track_get_path(i)
			var node := anim_root.get_node_or_null(NodePath(target.get_concatenated_names()))
			check(node == skeleton and target.get_subname_count() == 1 and skeleton.find_bone(target.get_subname(0)) >= 0, "Unresolved animation target: %s %s" % [name, target])
		player.play(name)
		player.advance(0.0)
		var first: Array[Transform3D] = []
		for i in skeleton.get_bone_count():
			first.append(skeleton.get_bone_pose(i))
		var moved := false
		for fraction in [0.25, 0.5, 0.75]:
			player.seek(animation.length * fraction, true)
			for i in skeleton.get_bone_count():
				var pose := skeleton.get_bone_pose(i)
				check(pose.is_finite(), "%s has a non-finite pose" % name)
				moved = moved or not pose.is_equal_approx(first[i])
		check(moved, "Clip did not animate the skeleton: " + name)
	actor.free()

	var demo_resource := load(spec.demo) as PackedScene
	if not demo_resource:
		check(false, "Missing preview: " + str(spec.demo))
		return
	var demo := demo_resource.instantiate() as Node3D
	root.add_child(demo)
	var subject := demo.get_node_or_null(NodePath(spec.subject))
	check(subject and subject.scene_file_path == spec.scene, "Preview must instance the reusable actor")
	if subject:
		var demo_player := subject.find_child("AnimationPlayer", true, false) as AnimationPlayer
		check(demo_player and demo_player.current_animation == spec.preview_clip, "Preview clip did not start")
	var cameras := demo.find_children("*", "Camera3D", true, false)
	check(cameras.size() == 1 and cameras[0].current, "Preview needs a current camera")
	check(demo.find_children("*", "CollisionObject3D", true, false).is_empty(), "Preview is visual only")
	for prop: String in spec.props:
		var instance := demo.get_node_or_null(NodePath(prop))
		var resource: Dictionary = spec.props[prop]
		check(instance and instance.scene_file_path == resource.path, "Preview prop missing: " + prop)
		if instance:
			check_textures(instance, int(resource.textures))
	demo.free()

func check_textures(model: Node, expected_count: int) -> void:
	var textures := {}
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		check(mi.mesh and mi.mesh.get_surface_count() > 0, "Missing mesh: " + mi.name)
		if not mi.mesh:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i) as BaseMaterial3D
			check(mat != null, "Missing surface material: " + mi.name)
			if not mat:
				continue
			for slot in [BaseMaterial3D.TEXTURE_ALBEDO, BaseMaterial3D.TEXTURE_NORMAL]:
				var texture := mat.get_texture(slot)
				if texture:
					check(texture.get_width() > 0 and texture.get_height() > 0, "Empty texture")
					textures[texture.get_instance_id()] = true
	check(textures.size() == expected_count, "Expected %d embedded textures on %s, found %d" % [expected_count, model.name, textures.size()])
