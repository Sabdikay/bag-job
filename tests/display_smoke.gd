extends SceneTree
## godot --headless --path . --script res://tests/display_smoke.gd
const CASES := "res://tests/fixtures/displays/"
const SCENES := "res://scenes/objects/displays/collection/"
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)

func _mm(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2]) / 1000.0

func _check_texture(texture: Texture2D, size: Array, label: String) -> void:
	if size.is_empty():
		_check(texture == null, label + ": unexpected texture")
	else:
		_check(texture != null and texture.get_size() == Vector2(size[0], size[1]), label + ": missing or resized texture")

func _verify(slug: String, spec: Dictionary) -> void:
	var scene := load(SCENES + slug + ".tscn") as PackedScene
	_check(scene != null, slug + ": missing scene")
	if scene == null:
		return
	var prop := scene.instantiate() as Node3D
	root.add_child(prop)
	var model := prop.get_node_or_null("Model") as Node3D
	_check(model != null and prop.transform == Transform3D.IDENTITY and model.transform == Transform3D.IDENTITY, slug + ": model or placement changed")
	_check(prop.get_script() == null, slug + ": unexpected behavior")
	for child in prop.find_children("*", "", true, false):
		_check(child.get_script() == null and not (child is CollisionObject3D or child is CollisionShape3D), slug + ": expected an inert display")
	var names: Array[String] = []
	var materials: Dictionary = {}
	var bounds := AABB()
	var have_bounds := false
	if model != null:
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			names.append(String(mesh.name))
			_check(mesh.mesh != null, slug + ": missing mesh")
			if mesh.mesh == null:
				continue
			var box := mesh.global_transform * mesh.get_aabb()
			bounds = bounds.merge(box) if have_bounds else box
			have_bounds = true
			for surface in mesh.mesh.get_surface_count():
				var mat := mesh.get_active_material(surface) as BaseMaterial3D
				_check(mat != null, slug + ": missing PBR material")
				if mat == null:
					continue
				materials[mat.resource_name] = true
				if not spec.materials.has(mat.resource_name):
					continue
				var expected: Dictionary = spec.materials[mat.resource_name]
				var label := slug + "/" + mat.resource_name
				_check_texture(mat.albedo_texture, expected.get("albedo", []), label + "/albedo")
				_check_texture(mat.normal_texture, expected.get("normal", []), label + "/normal")
				_check(mat.normal_enabled == expected.has("normal"), label + ": wrong normal-map state")
	names.sort()
	_check(names == spec.meshes, slug + ": unexpected mesh nodes " + str(names))
	_check(materials.size() == spec.materials.size(), slug + ": unexpected material count")
	for material in spec.materials:
		_check(materials.has(material), slug + ": missing " + str(material))
	# The GLB importer may quantize vertex positions. Check both corners within 0.1 mm.
	_check(have_bounds and bounds.position.distance_to(_mm(spec.gltf_bounds_min_mm)) < 0.0001 and bounds.end.distance_to(_mm(spec.gltf_bounds_max_mm)) < 0.0001, slug + ": bounds or pivot changed: " + str(bounds))
	prop.free()

func _run() -> void:
	var cases := 0
	for filename in DirAccess.get_files_at(CASES):
		if not filename.ends_with(".json"):
			continue
		var spec = JSON.parse_string(FileAccess.get_file_as_string(CASES + filename))
		_check(spec is Dictionary, filename + ": invalid fixture")
		if spec is Dictionary:
			_verify(filename.get_basename(), spec)
			cases += 1
	_check(cases > 0, "No display fixtures found")
	print("Display smoke: %d case(s), %d failure(s)" % [cases, failures])
	quit(1 if failures else 0)
