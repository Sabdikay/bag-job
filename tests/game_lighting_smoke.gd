extends SceneTree
## Verify shared world lighting covers existing meshes and later-spawned models.

const WORLD_SCENES: Array[String] = [
	"res://scenes/greybox_test_room.tscn",
	"res://scenes/levels/test_room.tscn",
	"res://scenes/tools/asset_lab.tscn",
]
const LATER_MODELS: Array[String] = [
	"res://assets/weapons/cartoon_ar15/cartoon_ar15.glb",
	"res://assets/weapons/cartoon_pistol/cartoon_pistol.glb",
	"res://assets/characters/cool_guy/character.glb",
	"res://assets/characters/officer/police_officer.glb",
	"res://assets/characters/security_guard/security_guard.glb",
]
var _failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_guard_cloth()
	_check(ProjectSettings.get_setting("rendering/environment/defaults/default_environment")
		== "res://lighting/studio_environment.tres", "Project fallback environment")
	# The obsolete Main player lacks CoolGuy/DamageHitboxes. Check its lighting
	# composition without running that unrelated, already broken player controller.
	var legacy: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_check(legacy.has_node("TestRoom/GameLighting/WorldEnvironment"), "Legacy Main composes shared lighting")
	legacy.free()
	for path: String in WORLD_SCENES:
		var scene: Node = (load(path) as PackedScene).instantiate()
		root.add_child(scene)
		current_scene = scene
		await process_frame
		await process_frame
		var environments: Array[Node] = scene.find_children("*", "WorldEnvironment", true, false)
		_check(environments.size() == 1, "%s must have exactly one WorldEnvironment" % path)
		var environment_node := environments[0] as WorldEnvironment
		var environment: Environment = environment_node.environment
		_check(environment_node.get_viewport().find_world_3d().environment == environment, "Shared world uses game environment")
		_check(environment.tonemap_mode == Environment.TONE_MAPPER_AGX, "AgX in %s" % path)
		_check(environment.reflected_light_source == Environment.REFLECTION_SOURCE_SKY, "Sky reflections in %s" % path)
		_check(is_equal_approx(environment.tonemap_exposure, 1.9), "Calibrated exposure in %s" % path)
		for camera: Node in scene.find_children("*", "Camera3D", true, false):
			_check((camera as Camera3D).environment == null, "Camera must not override the shared environment")
		var lights: Array[Node] = scene.find_children("*", "DirectionalLight3D", true, false)
		_check(lights.size() == 4, "Exactly one rig in %s" % path)
		for node: Node in lights:
			var light := node as DirectionalLight3D
			_check(light.light_cull_mask & 0xFFFFF == 0xFFFFF, "Studio lights cover all 20 visual layers")
			_check(not light.visible or light.shadow_enabled, "Gameplay lights must respect enclosing walls")
		var before: int = _check_meshes(scene, environment_node.get_viewport().find_world_3d())
		_check(before > 0, "World contains checked meshes")
		if path == WORLD_SCENES[0]:
			_check_room_probes(scene)
			# Added after the world is ready, as pickups and remote avatars are.
			for model_path: String in LATER_MODELS:
				var model: Node = (load(model_path) as PackedScene).instantiate()
				scene.add_child(model)
			var new_mesh := MeshInstance3D.new()
			new_mesh.mesh = SphereMesh.new()
			new_mesh.layers = 1 << 19
			scene.add_child(new_mesh)
			await process_frame
			_check(_check_meshes(scene, environment_node.get_viewport().find_world_3d()) > before,
				"Later-spawned guns, characters and custom-layer meshes share lighting")
		print("Checked game lighting: %s (%d existing meshes)" % [path, before])
		current_scene = null
		scene.queue_free()
		await process_frame
		await process_frame
	if _failures.is_empty():
		print("Game lighting smoke test passed")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _check_meshes(scene: Node, world: World3D) -> int:
	var meshes: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	for node: Node in meshes:
		var mesh := node as MeshInstance3D
		_check(mesh.get_world_3d() == world, "%s shares the lit World3D" % mesh.get_path())
		if mesh.mesh == null:
			continue
		var path: String = str(mesh.get_path())
		# These are intentionally luminous FX or unlit wayfinding, not model bodies.
		if path.contains("/FloorGrid/") or path.to_lower().contains("flash"):
			continue
		for surface: int in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			if material != null:
				_check(material.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED,
					"Physical model material must receive light: %s" % path)
	return meshes.size()


func _check_room_probes(scene: Node) -> void:
	var probes: Array[Node] = scene.find_children("*", "ReflectionProbe", true, false)
	_check(probes.size() == 2, "Both greybox room sections have a reflection probe")
	for node: Node in probes:
		var probe := node as ReflectionProbe
		_check(probe.update_mode == ReflectionProbe.UPDATE_ONCE and probe.box_projection, "Static room capture")
		_check(probe.cull_mask == 2 and not probe.interior, "Capture static geometry plus open-roof sky")
	for node: Node in scene.get_node("Geometry").find_children("*", "MeshInstance3D", true, false):
		_check((node as MeshInstance3D).layers & 2 != 0, "Room geometry appears in reflection captures")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _check_guard_cloth() -> void:
	var guard: Node = (load("res://assets/characters/security_guard/security_guard.glb") as PackedScene).instantiate()
	var cloth_names: Array[String] = ["M_JacketNylon", "M_JacketRib", "M_JacketLining",
		"M_Shirt", "M_TieBlack", "M_Trousers", "M_CapCotton", "M_PrintWhite"]
	var checked: Dictionary = {}
	for node: Node in guard.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			var finish := mesh.get_active_material(surface) as StandardMaterial3D
			if source == null:
				continue
			if source.resource_name not in cloth_names:
				_check(finish == source, "Guard eyes, leather and metal retain imported materials")
				continue
			checked[source.resource_name] = true
			_check(finish != source, "Cloth adjustment does not mutate imported source")
			_check(finish.roughness >= 0.8 and is_equal_approx(finish.metallic_specular, 0.25), "Matte cloth finish")
			_check(finish.albedo_texture == source.albedo_texture and finish.normal_texture == source.normal_texture,
				"Cloth keeps its imported colour and normal textures")
	_check(checked.size() == cloth_names.size(), "All intended guard clothing materials adjusted")
	guard.free()
