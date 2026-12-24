extends SceneTree
## Check the visual pair without the showcase's pickup or pricing scripts.
const STUDS := preload("res://scenes/objects/earrings/earrings_studs.tscn")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1

func _run() -> void:
	var studs := STUDS.instantiate() as Node3D
	root.add_child(studs)
	var model := studs.get_node_or_null("Model") as Node3D
	_check(studs.transform == Transform3D.IDENTITY and model != null and model.transform == Transform3D.IDENTITY, "Changed the authored origin")
	var settings := studs.find_children("*", "MeshInstance3D", true, false)
	_check(settings.size() == 1, "Expected one metal mesh for both settings")
	if settings.size() == 1:
		var setting := settings[0] as MeshInstance3D
		_check(setting.name == &"Studs" and setting.mesh != null, "Missing the stud settings")
		if setting.mesh != null:
			var metal := setting.get_active_material(0)
			_check(metal is BaseMaterial3D and metal.resource_name == "M_White_Polished", "Lost the polished white metal")
	var groups := studs.find_children("*", "MultiMeshInstance3D", true, false)
	_check(groups.size() == 1, "Expected one instanced pair")
	if groups.size() == 1:
		var pair := groups[0] as MultiMeshInstance3D
		_check(pair.name == &"Gems_round_diamond" and pair.multimesh != null and pair.multimesh.mesh != null and pair.multimesh.instance_count == 2, "Missing one or both round diamonds")
		var optics := pair.material_override as ShaderMaterial
		_check(optics != null and optics.shader != null and optics.get_shader_parameter("studio") is Texture2D and optics.get_shader_parameter("plane_count") > 0, "Missing diamond optics")
	# Check the original placements in the imported mesh (before GPU instancing).
	var source := (studs.get("model") as PackedScene).instantiate() as Node3D
	var positions: Array[float] = []
	for stone: MeshInstance3D in source.find_children("round_diamond_*", "MeshInstance3D", true, false):
		positions.append(stone.position.x)
		_check(is_equal_approx(stone.position.y, 0.0033) and is_zero_approx(stone.position.z), "Diamond no longer sits in its setting")
	positions.sort()
	_check(positions.size() == 2 and is_equal_approx(positions[0], -0.009) and is_equal_approx(positions[1], 0.009), "Expected symmetric stones spaced 18 mm apart")
	source.free()
	_check(not studs.has_method("take") and not studs.has_signal("taken") and studs.find_children("*", "CollisionObject3D", true, false).is_empty(), "Decorative earrings became interactive")
	studs.free()
	print("Diamond stud smoke: %d failure(s)" % failures)
	quit(1 if failures else 0)
