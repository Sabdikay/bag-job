extends SceneTree
## Run: godot --headless --path . --script res://tests/earring_smoke.gd
const CASES := "res://tests/fixtures/earrings/"
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1

func _run() -> void:
	var files := DirAccess.get_files_at(CASES)
	var tested := 0
	for file in files:
		if not file.ends_with(".json"):
			continue
		var slug := file.get_basename()
		var spec = JSON.parse_string(FileAccess.get_file_as_string(CASES + file))
		_check(spec is Dictionary, slug + ": invalid fixture")
		if spec is not Dictionary:
			continue
		var scene := load("res://scenes/objects/earrings/%s.tscn" % slug) as PackedScene
		_check(scene != null, slug + ": missing scene")
		if scene == null:
			continue
		var wrapper := scene.instantiate() as Node3D
		root.add_child(wrapper)
		_check(wrapper.transform == Transform3D.IDENTITY, slug + ": placement changed")
		var model := wrapper.get_node_or_null("Model") as Node3D
		_check(model != null, slug + ": missing model")
		if model == null:
			wrapper.free()
			continue
		_check(model.transform == Transform3D.IDENTITY, slug + ": model offset changed")
		_check(not wrapper.has_method("take") and not wrapper.has_signal("taken"), slug + ": interactive")
		for prop in wrapper.get_property_list():
			_check(prop.name not in ["price", "takeable"], slug + ": loot state")
		_check(model.find_children("*", "CollisionObject3D", true, false).is_empty(), slug + ": collision")
		var groups := {}
		for group: MultiMeshInstance3D in model.find_children("*", "MultiMeshInstance3D", true, false):
			var key := String(group.name).trim_prefix("Gems_")
			var mm := group.multimesh
			_check(not groups.has(key) and mm != null and mm.mesh != null, slug + ": missing or duplicate gem geometry")
			if mm:
				groups[key] = mm.instance_count
			var mat := group.material_override as ShaderMaterial
			_check(mat != null and mat.shader != null, slug + ": missing gem shader")
			if mat:
				_check(mat.get_shader_parameter("studio") is Texture2D and mat.get_shader_parameter("plane_count") > 0, slug + ": missing reflections or cut planes")
		_check(groups.size() == spec.groups.size(), slug + ": unexpected gem groups")
		for key in spec.groups:
			_check(groups.get(key, -1) == int(spec.groups[key]), slug + ": wrong count for " + key)
		var metals: Array[String] = []
		var materials: Array[String] = []
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			metals.append(String(mesh.name))
			_check(mesh.mesh != null, slug + ": missing setting geometry")
			if mesh.mesh:
				for i in mesh.mesh.get_surface_count():
					var mat := mesh.get_active_material(i)
					_check(mat is BaseMaterial3D, slug + ": missing metal material")
					if mat != null and mat.resource_name not in materials:
						materials.append(mat.resource_name)
		metals.sort()
		materials.sort()
		_check(metals == spec.metals and materials == spec.materials, slug + ": wrong setting/materials: " + str([metals, materials]))
		var packed := wrapper.get("model") as PackedScene
		var authored := packed.instantiate() as Node3D
		for key in spec.groups:
			var stones := authored.find_children(key + "_*", "MeshInstance3D", true, false)
			var left := 0
			var right := 0
			for stone: MeshInstance3D in stones:
				var position_in_model := stone.position
				var ancestor := stone.get_parent_node_3d()
				while ancestor != null and ancestor != authored:
					position_in_model = ancestor.transform * position_in_model
					ancestor = ancestor.get_parent_node_3d()
				if position_in_model.x < 0:
					left += 1
				elif position_in_model.x > 0:
					right += 1
			_check(left > 0 and left == right and left + right == int(spec.groups[key]), slug + ": stone placements no longer form a pair")
		authored.free()
		tested += 1
		print("%s: %s; setting %s; materials %s" % [slug, groups, metals, materials])
		wrapper.free()
	_check(tested > 0, "No earring cases ran")
	print("Earring smoke: %d case(s), %d failure(s)" % [tested, failures])
	quit(1 if failures else 0)
