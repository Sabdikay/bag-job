extends SceneTree
## Run: godot --headless --path . --script res://tests/watch_smoke.gd
const CASES := "res://tests/fixtures/watches/"
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1

func _angle(model: Node, key: String, radians: float) -> void:
	var part := model.find_child(key, true, false) as Node3D
	if part:
		_check(absf(angle_difference(part.rotation.y, radians)) < 0.0001, key + ": incorrect movement")

func _run() -> void:
	var tested := 0
	for file in DirAccess.get_files_at(CASES):
		if not file.ends_with(".json"):
			continue
		var slug := file.get_basename()
		var spec = JSON.parse_string(FileAccess.get_file_as_string(CASES + file))
		var scene := load("res://scenes/objects/watches/%s.tscn" % slug) as PackedScene
		_check(spec is Dictionary and scene != null, slug + ": invalid scene or fixture")
		if spec is not Dictionary or scene == null:
			continue
		var watch = scene.instantiate()
		_check(watch.real_time and not watch.chronograph_running and watch.start_time == Vector3i(10, 9, 36), slug + ": wrong defaults")
		watch.real_time = false
		root.add_child(watch)
		var model := watch.get_node_or_null("Model") as Node3D
		_check(model != null and watch.transform == Transform3D.IDENTITY, slug + ": missing model or modified placement")
		if model == null:
			watch.free()
			continue
		_check(model.transform == Transform3D.IDENTITY and watch.is_processing(), slug + ": model offset or stopped clock")
		_check(not watch.has_method("take") and not watch.has_signal("taken"), slug + ": interactive")
		for prop in watch.get_property_list():
			_check(prop.name not in ["price", "takeable"], slug + ": loot state")
		_check(watch.find_children("*", "CollisionObject3D", true, false).is_empty() and model.find_children("*", "CollisionObject3D", true, false).is_empty(), slug + ": collision")
		var groups := {}
		for g: MultiMeshInstance3D in model.find_children("*", "MultiMeshInstance3D", true, false):
			var key := String(g.name).trim_prefix("Gems_")
			var mat := g.material_override as ShaderMaterial
			_check(not groups.has(key) and g.multimesh != null and g.multimesh.mesh != null and mat != null and mat.get_shader_parameter("plane_count") > 0 and mat.get_shader_parameter("studio") is Texture2D, slug + ": missing gem geometry/optics")
			if g.multimesh:
				groups[key] = g.multimesh.instance_count
		_check(groups.size() == spec.groups.size(), slug + ": unexpected gem groups")
		for key in spec.groups:
			_check(groups.get(key, -1) == int(spec.groups[key]), slug + ": wrong stone count for " + key)
		var parts: Array[String] = []
		var materials: Array[String] = []
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			parts.append(String(mesh.name))
			if mesh.name == "Crystal":
				var glass := mesh.material_override as ShaderMaterial
				_check(glass != null and glass.shader != null and glass.get_shader_parameter("studio") is Texture2D and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, slug + ": missing crystal reflection")
			for i in mesh.mesh.get_surface_count():
				var original := mesh.mesh.surface_get_material(i) as BaseMaterial3D
				_check(original != null, slug + ": missing source material")
				if original == null:
					continue
				var name := original.resource_name
				if name not in materials:
					materials.append(name)
				var mat := mesh.get_active_material(i) as BaseMaterial3D
				if mesh.name == "Crystal":
					continue
				_check(mat != null, slug + ": missing active material")
				if mat == null:
					continue
				if mesh.name == "Dial" and name.begins_with("M_Dial"):
					_check(mat != original and not mat.clearcoat_enabled and is_equal_approx(mat.roughness, 0.5), slug + ": dial reflection mismatch")
				for channel in spec.textures.get(name, {}):
					var size = spec.textures[name][channel]
					var tex = mat.get(channel)
					_check(tex is Texture2D and tex.get_width() == int(size[0]) and tex.get_height() == int(size[1]), slug + ": missing " + name + "/" + channel)
		parts.sort()
		materials.sort()
		_check(parts == spec.parts and materials == spec.materials, slug + ": missing watch parts or materials")
		const T := 13.037
		const BEAT := 13.0
		watch.set_clock(T)
		_angle(model, "HourHand", -TAU * T / 43200.0)
		_angle(model, "MinuteHand", -TAU * T / 3600.0)
		_angle(model, "SecondHand", -TAU * BEAT / 60.0)
		_angle(model, "Tourbillon", -TAU * BEAT / 60.0)
		_angle(model, "Balance", sin(T * TAU * 4.0) * 2.4)
		var ratios := {"CentreWheel": 60.0, "ThirdWheel": -8.0, "FourthWheel": 1.0, "Barrel1": -720.0, "Barrel2": 720.0}
		for key in ratios:
			_angle(model, key, -TAU * BEAT / 60.0 / float(ratios[key]))
		for key in ["ChronoHand", "MinuteCounter", "HourCounter"]:
			_angle(model, key, 0.0)
		watch.chronograph_running = true
		watch._process(11.375)
		_angle(model, "ChronoHand", -TAU * 11.375 / 60.0)
		_angle(model, "MinuteCounter", -TAU * 11.375 / 1800.0)
		_angle(model, "HourCounter", -TAU * 11.375 / 43200.0)
		watch.chronograph_reset()
		watch._process(1.0)
		for key in ["ChronoHand", "MinuteCounter", "HourCounter"]:
			_angle(model, key, 0.0)
		print("%s: %d parts, %d original materials, gems %s" % [slug, parts.size(), materials.size(), groups])
		tested += 1
		watch.free()
	_check(tested > 0, "No watch cases ran")
	print("Watch smoke: %d case(s), %d failure(s)" % [tested, failures])
	quit(1 if failures else 0)
