extends SceneTree
## Presets, saved overrides, resource isolation and fallback-renderer contract.

const RIG: PackedScene = preload("res://lighting/studio_rig.tscn")
const RIG_SCRIPT: Script = preload("res://lighting/studio_rig.gd")
var _failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var first: Node3D = RIG.instantiate() as Node3D
	var second: Node3D = RIG.instantiate() as Node3D
	_add_in_own_world(first)
	_add_in_own_world(second)
	var original: Environment = first.get_node("WorldEnvironment").environment
	var other: Environment = second.get_node("WorldEnvironment").environment
	_check(original != other and original.sky != other.sky, "Environments and skies must be isolated")
	_check(original.sky.sky_material != other.sky.sky_material, "Sky materials must be isolated")
	_check(is_equal_approx(original.tonemap_exposure, 0.95), "Character exposure")
	_check(original.reflected_light_source == Environment.REFLECTION_SOURCE_SKY, "Sky reflections enabled")
	_check(original.tonemap_mode == Environment.TONE_MAPPER_AGX, "AgX enabled")
	_check(not first.get_node("Top").visible, "Character preset hides top light")
	_check(first.get_node("Key").rotation_degrees.is_equal_approx(Vector3(-30.5, -38, 0)), "Key angle")
	_check(first.get_node("Fill").rotation_degrees.is_equal_approx(Vector3(-11, 52, 0)), "Fill angle")
	_check(first.get_node("Rim").rotation_degrees.is_equal_approx(Vector3(-31.5, 165, 0)), "Rim angle")

	first.set("preset", RIG_SCRIPT.Preset.PROP_SHOWCASE)
	var prop_environment: Environment = first.get_node("WorldEnvironment").environment
	_check(is_equal_approx(first.get_node("Key").light_energy, 1.3), "Prop key energy")
	_check(is_equal_approx(first.get_node("Fill").light_energy, 0.35), "Prop fill energy")
	_check(is_equal_approx(first.get_node("Rim").light_energy, 1.2), "Prop rim energy")
	_check(first.get_node("Top").visible, "Prop top light enabled")
	_check(is_equal_approx(prop_environment.tonemap_exposure, 0.85), "Prop exposure")
	_check(is_equal_approx(prop_environment.ambient_light_energy, 0.6), "Prop ambient energy")
	_check(is_equal_approx(prop_environment.adjustment_saturation, 1.25), "Prop saturation")
	first.set("exposure", 1.05)
	first.set("fill_energy", 0.42)
	first.set("shadow_distance", 8.0)
	first.set("enable_ssr", true)
	var forward_plus: bool = RenderingServer.get_current_rendering_method() == "forward_plus"
	_check(prop_environment.ssr_enabled == forward_plus, "SSR renderer fallback")
	_check(prop_environment.ssao_enabled == forward_plus, "SSAO renderer fallback")
	_check(prop_environment.ssil_enabled == forward_plus, "SSIL renderer fallback")
	_check(is_equal_approx(other.tonemap_exposure, 0.95), "Other instance unchanged")
	_check(is_equal_approx(RIG_SCRIPT.PROP_ENVIRONMENT.tonemap_exposure, 0.85), "Source resource unchanged")
	var saved := PackedScene.new()
	_check(saved.pack(first) == OK, "Pack tuned preset")
	var restored: Node3D = saved.instantiate() as Node3D
	_add_in_own_world(restored)
	_check(restored.get("preset") == RIG_SCRIPT.Preset.PROP_SHOWCASE, "Saved preset restored")
	_check(is_equal_approx(restored.get_node("Fill").light_energy, 0.42), "Saved energy override survives ready")
	_check(is_equal_approx(restored.get_node("WorldEnvironment").environment.tonemap_exposure, 1.05), "Saved exposure override survives ready")
	_check(is_equal_approx(restored.get_node("Key").directional_shadow_max_distance, 8.0), "Saved shadow distance")
	first.set("preset", RIG_SCRIPT.Preset.CHARACTER)
	_check(is_equal_approx(first.get_node("Fill").light_energy, 0.3), "Switch back resets energies")
	_check(not first.get_node("Top").visible, "Switch back disables top light")

	var test_scene: PackedScene = load("res://lighting/lighting_test.tscn") as PackedScene
	var preview: Node = test_scene.instantiate()
	_add_in_own_world(preview)
	_check(preview.has_node("ModelSlots/Character/CoolGuy"), "Character slot populated")
	_check(preview.has_node("ModelSlots/Prop/Pistol"), "Metal prop slot populated")
	_check(is_equal_approx(preview.get_node("Camera3D").fov, 32.0), "Preview field of view")
	var probe_scene: PackedScene = load("res://lighting/room_reflection_probe.tscn") as PackedScene
	var probe: ReflectionProbe = probe_scene.instantiate() as ReflectionProbe
	_check(probe.update_mode == ReflectionProbe.UPDATE_ONCE and probe.box_projection, "Room probe configuration")
	probe.free()
	for child: Node in root.get_children():
		if child is SubViewport:
			child.queue_free()
	await process_frame
	if _failures.is_empty():
		print("Studio lighting smoke test passed (renderer: %s)" % RenderingServer.get_current_rendering_method())
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _add_in_own_world(node: Node) -> void:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	root.add_child(viewport)
	viewport.add_child(node)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
