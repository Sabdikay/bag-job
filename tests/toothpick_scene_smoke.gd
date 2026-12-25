extends SceneTree
## Run after importing the project: godot --headless --path . --script res://tests/toothpick_scene_smoke.gd
const CASES := "res://tests/fixtures/toothpicks/"
const SCENES := "res://scenes/objects/mouth_props/"
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)

func _meters(mm: Array) -> Vector3:
	return Vector3(mm[0], mm[1], mm[2]) / 1000.0

func _map_matches(texture: Texture2D, size: Array) -> bool:
	return texture != null and texture.get_size() == Vector2(size[0], size[1])

func _verify(slug: String, spec: Dictionary) -> void:
	var packed := load(SCENES + slug + ".tscn") as PackedScene
	_check(packed != null, slug + ": missing scene")
	if packed == null:
		return
	var prop := packed.instantiate() as Node3D
	root.add_child(prop)
	var model := prop.get_node_or_null("Model") as Node3D
	_check(model != null and model.transform == Transform3D.IDENTITY and prop.transform == Transform3D.IDENTITY, slug + ": changed pivot or scale")
	_check(prop.get_script() == null, slug + ": unexpected script")
	for node in prop.find_children("*", "", true, false):
		_check(node.get_script() == null and not (node is CollisionObject3D or node is CollisionShape3D), slug + ": expected an inert prop")
	var meshes := prop.find_children("*", "MeshInstance3D", true, false)
	_check(meshes.size() == 1, slug + ": expected one mesh")
	if meshes.size() == 1:
		var body := meshes[0] as MeshInstance3D
		_check(body.name == &"Body" and body.mesh != null and body.mesh.get_surface_count() == 1, slug + ": invalid Body")
		if body.mesh != null and body.mesh.get_surface_count() == 1:
			var bounds := body.global_transform * body.get_aabb()
			_check(bounds.position.distance_to(_meters(spec.min_mm)) < 0.0001 and bounds.end.distance_to(_meters(spec.max_mm)) < 0.0001, slug + ": changed bounds " + str(bounds))
			_check(body.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() == int(spec.triangles) * 3, slug + ": geometry changed")
			var mat := body.get_active_material(0) as BaseMaterial3D
			_check(mat != null and mat.resource_name == spec.material, slug + ": missing wood material")
			if mat != null:
				_check(_map_matches(mat.albedo_texture, spec.albedo), slug + ": albedo map missing or resized")
				_check(mat.normal_enabled and _map_matches(mat.normal_texture, spec.normal), slug + ": normal map missing or resized")
	prop.free()

func _run() -> void:
	var count := 0
	for file in DirAccess.get_files_at(CASES):
		if not file.ends_with(".json"):
			continue
		var spec = JSON.parse_string(FileAccess.get_file_as_string(CASES + file))
		_check(spec is Dictionary, file + ": invalid fixture")
		if spec is Dictionary:
			_verify(file.get_basename(), spec)
			count += 1
	_check(count > 0, "No toothpick fixtures")
	print("Toothpick smoke: %d case(s), %d failure(s)" % [count, failures])
	quit(1 if failures else 0)
