extends SceneTree
## godot --headless --path . --script res://tests/necklace_display_smoke.gd
## Graphical verification: omit --headless and append -- --capture.

const ROOM: PackedScene = preload("res://scenes/greybox_test_room.tscn")
const VARIANTS: Array[String] = ["emerald", "diamond", "ruby", "sapphire"]

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var room := ROOM.instantiate() as Node3D
	root.add_child(room)
	current_scene = room
	var display := room.get_node("Props/NecklaceDisplay") as SlotContentRandomizer
	var slot := display.get_node("NecklaceSlot") as Marker3D
	var plinth := room.get_node("Props/EastDisplay") as StaticBody3D
	var support := (plinth.get_node("Collision") as CollisionShape3D).shape as BoxShape3D
	var player := room.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	await physics_frame
	_check(display.model_scenes.size() == 4, "All four necklace variants are configured")
	_check(slot.get_child_count() == 1, "Room creation immediately spawns exactly one necklace")
	_check(not room.has_node("Props/ValuableB"), "Necklace replaces the eastern blue placeholder")
	_check(is_equal_approx(display.global_position.y, plinth.global_position.y + support.size.y / 2.0),
		"Necklace slot rests on the existing plinth top")
	print("Initial room necklace: ", display.get_selection())

	for variant: int in range(VARIANTS.size()):
		_select_variant(display, variant)
		var model := slot.get_child(0).get_node("Model") as Node3D
		var bounds: AABB = _visible_bounds(model, display)
		print(VARIANTS[variant], " visible bounds: ", bounds)
		_check(bounds.size.is_equal_approx(Vector3(0.73982, 0.0586435, 1.1953378)),
			"%s has the calibrated necklace dimensions" % VARIANTS[variant])
		_check(bounds.position.y >= 0.0 and bounds.position.y < 0.005,
			"%s sits above the surface without visible floating or penetration" % VARIANTS[variant])
		var chain_bottom: float = _visible_bounds(model.get_node("Chain_Block") as Node3D, display).position.y
		var gem_bottom: float = _visible_bounds(model.get_node("Icosphere") as Node3D, display).position.y
		_check(absf(chain_bottom - 0.001) < 0.0001 and absf(gem_bottom - 0.001) < 0.0001,
			"%s seats both the chain and the pendant on the surface" % VARIANTS[variant])
		_check(absf(bounds.get_center().x) < 0.001 and absf(bounds.get_center().z) < 0.001,
			"%s is centred on its support" % VARIANTS[variant])
		_check(bounds.position.x > -support.size.x / 2.0 and bounds.end.x < support.size.x / 2.0
			and bounds.position.z > -support.size.z / 2.0 and bounds.end.z < support.size.z / 2.0,
			"%s fits fully inside the existing plinth footprint" % VARIANTS[variant])
		_check(not (model.get_node("Cutter") as MeshInstance3D).visible,
			"%s hides the exported modelling helper" % VARIANTS[variant])
		_check((model.get_node("Icosphere") as Node3D).global_position.z > display.global_position.z,
			"%s pendant faces the southern approach" % VARIANTS[variant])
		var materials: Array[Material] = []
		var preserved: bool = true
		for mesh: MeshInstance3D in _meshes(model):
			if not mesh.is_visible_in_tree():
				continue
			preserved = preserved and mesh.material_override == null
			for surface: int in range(mesh.mesh.get_surface_count()):
				var material: Material = mesh.get_active_material(surface)
				preserved = preserved and mesh.get_surface_override_material(surface) == null
				if material != null and material not in materials:
					materials.append(material)
		_check(preserved and materials.size() == 2, "%s preserves gold and gemstone materials" % VARIANTS[variant])

	display.model_weights = PackedFloat32Array()
	var seen: Dictionary = {}
	var single: bool = true
	for generation_seed: int in range(64):
		display.regenerate(generation_seed)
		var selection: PackedInt32Array = display.get_selection()
		single = single and slot.get_child_count() == 1 and selection.size() == 1
		seen[selection[0]] = true
	_check(single, "Repeated generation replaces the necklace without accumulating models")
	_check(seen.size() == 4 and not seen.has(-1), "Random selection reaches all four necklaces")
	display.regenerate(42)
	var replay: PackedInt32Array = display.get_selection()
	display.regenerate(42)
	_check(display.get_selection() == replay, "Explicit seed reproduces the chosen variant")

	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await _capture(room, display, player)
	print("Necklace display smoke check: %s" % ("PASS" if _failures == 0 else "%d FAILURES" % _failures))
	quit(0 if _failures == 0 else 1)


func _select_variant(display: SlotContentRandomizer, variant: int) -> void:
	var weights := PackedFloat32Array([0, 0, 0, 0])
	weights[variant] = 1.0
	display.model_weights = weights
	display.regenerate(0)


func _capture(room: Node3D, display: SlotContentRandomizer, player: CharacterBody3D) -> void:
	DirAccess.make_dir_recursive_absolute("res://reports/necklaces")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	room.get_node("HUD").hide()
	player.hide()
	var camera := Camera3D.new()
	room.add_child(camera)
	camera.current = true
	camera.fov = 55.0
	for variant: int in range(VARIANTS.size()):
		_select_variant(display, variant)
		camera.global_position = display.global_position + Vector3(0.15, 1.4, 1.1)
		camera.look_at(display.global_position)
		await _save_capture(VARIANTS[variant])
	var eye_height: float = (player.get_node("Camera3D") as Camera3D).position.y
	camera.global_position = Vector3(7.7, eye_height, -1.9)
	camera.look_at(display.global_position)
	await _save_capture("eye_level")
	camera.global_position = Vector3(5, eye_height, -0.5)
	camera.look_at(display.global_position)
	await _save_capture("approach")


func _save_capture(filename: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://reports/necklaces/%s.png" % filename) == OK,
		"Saved graphical verification: %s" % filename)


func _visible_bounds(node: Node3D, relative_to: Node3D) -> AABB:
	var result := AABB()
	var first: bool = true
	for mesh: MeshInstance3D in _meshes(node):
		if not mesh.is_visible_in_tree():
			continue
		var to_display: Transform3D = relative_to.global_transform.affine_inverse() * mesh.global_transform
		for surface: int in range(mesh.mesh.get_surface_count()):
			var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex: Vector3 in vertices:
				var point: Vector3 = to_display * vertex
				if first:
					result = AABB(point, Vector3.ZERO)
					first = false
				else:
					result = result.expand(point)
	return result


func _meshes(node: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		result.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		result.append_array(_meshes(child))
	return result


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		_failures += 1
		push_error("FAIL: " + description)
