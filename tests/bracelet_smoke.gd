extends SceneTree
## Run with: godot --headless --path . --script res://tests/bracelet_smoke.gd
const CASES := {
	"tennis_bracelet": {"round_diamond": 47},
	"charm_bracelet": {"round_diamond": 16, "round_ruby": 4, "round_sapphire": 4},
}
var failures: Array[String] = []
func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, reason: String) -> void:
	if not value:
		failures.append(reason)
		printerr(reason)

func _run() -> void:
	for slug: String in CASES:
		var scene := load("res://scenes/objects/bracelets/%s.tscn" % slug) as PackedScene
		_check(scene != null, "%s: failed to load" % slug)
		if not scene:
			continue
		var wrapper := scene.instantiate() as Node3D
		root.add_child(wrapper)
		var model := wrapper.get_node_or_null("Model") as Node3D
		_check(model != null, "%s: no model" % slug)
		if not model:
			wrapper.free()
			continue
		_check(not wrapper.has_method("take") and not wrapper.has_signal("taken"), "%s: interactive" % slug)
		for prop in wrapper.get_property_list():
			_check(prop.name != "price" and prop.name != "takeable", "%s: unexpected loot property" % slug)
		_check(model.find_children("*", "CollisionObject3D", true, false).is_empty(), "%s: collision" % slug)
		var groups := {}
		for group: MultiMeshInstance3D in model.find_children("*", "MultiMeshInstance3D", true, false):
			var k := String(group.name).trim_prefix("Gems_")
			groups[k] = group.multimesh.instance_count
			_check(group.multimesh.mesh != null, "%s: empty gem geometry" % slug)
			var m := group.material_override as ShaderMaterial
			_check(m != null and m.shader != null, "%s: missing gem shader" % slug)
			if m:
				_check(m.get_shader_parameter("studio") is Texture2D, "%s: missing gem reflection source" % slug)
				_check(m.get_shader_parameter("plane_count") > 0, "%s: missing cut definition" % slug)
		_check(groups == CASES[slug], "%s: incorrect stone instances: %s" % [slug, groups])
		var parts := model.find_children("*", "MeshInstance3D", true, false)
		_check(not parts.is_empty(), "%s: missing setting" % slug)
		for mesh: MeshInstance3D in parts:
			for i in mesh.mesh.get_surface_count():
				_check(mesh.mesh.surface_get_material(i) != null, "%s: missing metal material" % slug)
		print("%s: %s, %d metal nodes" % [slug, groups, parts.size()])
		wrapper.free()
	print("Bracelet smoke: %d failure(s)" % failures.size())
	quit(1 if not failures.is_empty() else 0)
