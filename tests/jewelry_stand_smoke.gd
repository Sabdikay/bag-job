extends SceneTree
## godot --headless --path . --script res://tests/jewelry_stand_smoke.gd
## Omit --headless and append -- --capture for three PNGs in reports/jewelry/.

const ROOM: PackedScene = preload("res://scenes/greybox_test_room.tscn")
const STAND: PackedScene = preload("res://scenes/objects/jewelry_stand.tscn")
const SLIT_TOP: float = 0.00235784 # Original dark rectangle's top, relative to velvet.

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var room := ROOM.instantiate() as Node3D
	root.add_child(room)
	current_scene = room
	var stand := room.get_node("Props/JewelryStand") as StaticBody3D
	var tray := stand.get_node("Tray") as Node3D
	var slots := tray.get_node("Slots") as SlotContentRandomizer
	print("Initial room layout: ", slots.get_selection())
	var player := room.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	await physics_frame
	await physics_frame
	_check(slots.get_child_count() == 12, "Real main scene contains twelve slots")
	_check(slots.model_scenes.size() == 5, "All five model wrappers participate")
	_check(is_equal_approx(stand.global_position.y, 1.0), "Stand feet rest on the existing plinth")
	_check(_bounds(tray.get_node("Model") as Node3D, stand).size.is_equal_approx(
		Vector3(1.647, 0.189, 1.602)), "Imported stand has the intended metre scale")
	_check(_bounds(tray.get_node("Model") as Node3D, stand).position.y > -0.0001,
		"Imported stand does not penetrate its support")
	_check(_materials(tray.get_node("Model")) == 3, "Wood, velvet and slit materials preserved")

	# Match each marker against the actual imported slit mesh, not a second grid.
	var slit_meshes: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in _meshes(tray.get_node("Model")):
		if mesh.mesh.get_surface_count() == 1:
			slit_meshes.append(mesh)
	_check(slit_meshes.size() == 12, "Source GLB contains twelve separate slit meshes")
	for slot_index: int in range(12):
		var slot := slots.get_child(slot_index) as Marker3D
		_check(slot.name == "RingSlot_%02d" % (slot_index + 1), "Slot has stable name: %s" % slot.name)
		var matches: int = 0
		for slit: MeshInstance3D in slit_meshes:
			var slit_bounds: AABB = _bounds(slit, tray)
			var centre: Vector3 = slit_bounds.get_center()
			if Vector2(centre.x, centre.z).distance_to(Vector2(slot.position.x, slot.position.z)) < 0.0001:
				matches += 1
		_check(matches == 1, "%s matches exactly one original slit" % slot.name)

	# Check every variant at every slot, independent of the random draw.
	for variant: int in range(slots.model_scenes.size()):
		var geometry_ok: bool = true
		for slot: Marker3D in slots.get_children():
			var ring := slots.model_scenes[variant].instantiate() as Node3D
			slot.add_child(ring)
			var ring_bounds: AABB = _bounds(ring, slot)
			var top: float = ring_bounds.end.y
			geometry_ok = geometry_ok and ring_bounds.position.y > -0.115
			geometry_ok = geometry_ok and ring_bounds.position.y < -0.095
			geometry_ok = geometry_ok and top > 0.18
			geometry_ok = geometry_ok and ring_bounds.size.x < 0.34
			# The opening stays inside the rectangle; the hidden arc sits in the case below.
			for mesh: MeshInstance3D in _meshes(ring):
				var to_slot: Transform3D = slot.global_transform.affine_inverse() * mesh.global_transform
				for surface: int in range(mesh.mesh.get_surface_count()):
					var arrays: Array = mesh.mesh.surface_get_arrays(surface)
					var points: PackedVector3Array = to_slot * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
					var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
					for point: Vector3 in points:
						if absf(point.y - SLIT_TOP) <= 0.000001:
							geometry_ok = geometry_ok and _inside_slit(point)
					for triangle: int in range(0, indices.size(), 3):
						for edge: int in range(3):
							var first: Vector3 = points[indices[triangle + edge]]
							var second: Vector3 = points[indices[triangle + (edge + 1) % 3]]
							if (first.y - SLIT_TOP) * (second.y - SLIT_TOP) < 0.0:
								var crossing: Vector3 = first.lerp(second, (SLIT_TOP - first.y) / (second.y - first.y))
								geometry_ok = geometry_ok and _inside_slit(crossing)
			var tray_bounds: AABB = _bounds(ring, tray)
			geometry_ok = geometry_ok and tray_bounds.position.y > -0.21
			geometry_ok = geometry_ok and tray_bounds.position.x > -1.4639
			geometry_ok = geometry_ok and tray_bounds.end.x < 1.4640
			geometry_ok = geometry_ok and tray_bounds.position.z > -1.4287
			geometry_ok = geometry_ok and tray_bounds.end.z < 1.4242
			_check(_materials(ring) == (1 if variant < 2 else 2),
				"Variant %d retains its materials at %s" % [variant, slot.name])
			ring.free()
		_check(geometry_ok, "Variant %d buries its lower hoop, fits every slit opening and clears the case bottom" % variant)

	var seen: Dictionary = {}
	var layouts: Dictionary = {}
	var all_full: bool = true
	var no_neighbour_repeats: bool = true
	var no_ring_overlaps: bool = true
	for seed_value: int in range(40):
		slots.regenerate(seed_value)
		var selection: PackedInt32Array = slots.get_selection()
		layouts[str(selection)] = true
		for index: int in range(12):
			seen[selection[index]] = true
			all_full = all_full and slots.get_child(index).get_child_count() == 1
			for other: int in range(index):
				var first := slots.get_child(index) as Marker3D
				var second := slots.get_child(other) as Marker3D
				if first.position.distance_to(second.position) < 0.661:
					no_neighbour_repeats = no_neighbour_repeats and selection[index] != selection[other]
				no_ring_overlaps = no_ring_overlaps and not _bounds(first.get_child(0) as Node3D, tray).intersects(
					_bounds(second.get_child(0) as Node3D, tray))
	_check(all_full, "Forty regenerations leave exactly one ring in every slit")
	_check(no_neighbour_repeats, "Horizontal and vertical neighbours differ across forty layouts")
	_check(no_ring_overlaps, "Ring geometry bounds never overlap across forty layouts")
	_check(seen.size() == 5 and not seen.has(-1), "Random selection reaches all five variants")
	_check(layouts.size() > 1, "Different seeds produce different combinations")
	slots.regenerate(123)
	var repeatable: PackedInt32Array = slots.get_selection()
	slots.regenerate(123)
	_check(slots.get_selection() == repeatable, "Explicit seed reproduces a layout")
	slots.regenerate()
	var random_layout: PackedInt32Array = slots.get_selection()
	var fresh := STAND.instantiate() as Node3D
	root.add_child(fresh)
	var fresh_slots := fresh.get_node("Tray/Slots") as SlotContentRandomizer
	_check(fresh_slots.get_selection() != random_layout, "Fresh instance uses a new random combination")
	fresh.free()

	slots.filled_slot_count = 6
	slots.model_weights = PackedFloat32Array([0, 0, 0, 0, 1])
	slots.regenerate(7)
	_check(_ring_count(slots) == 6, "Fill count reduces occupancy and clears previous models")
	_check(slots.get_selection().count(4) == 6, "Zero weights disable models; a single model fills neighbours")
	slots.filled_slot_count = 100
	slots.regenerate(8)
	_check(_ring_count(slots) == 12, "Fill count is bounded by actual slots")
	slots.filled_slot_count = 0
	slots.regenerate()
	_check(_ring_count(slots) == 0, "Zero fill clears all content immediately")
	slots.filled_slot_count = 12
	slots.model_weights = PackedFloat32Array([0, 0, 0, 0, 0])
	slots.regenerate()
	_check(_ring_count(slots) == 0, "No enabled model leaves clean empty slots")
	slots.model_weights = PackedFloat32Array()
	slots.regenerate(42)

	# Real physics rays check the recess and each rail of the static stand.
	for local_point: Vector3 in [Vector3.ZERO, Vector3(-0.74, 0, 0), Vector3(0.74, 0, 0),
		Vector3(0, 0, -0.72), Vector3(0, 0, 0.72)]:
		var origin: Vector3 = stand.to_global(local_point + Vector3.UP)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 1.1)
		var hit: Dictionary = stand.get_world_3d().direct_space_state.intersect_ray(query)
		_check(hit.get("collider") == stand, "Stand collision supports ray at %s" % local_point)
		if hit.get("collider") == stand:
			var expected_y: float = 1.056539 if local_point == Vector3.ZERO else 1.189
			_check(absf((hit["position"] as Vector3).y - expected_y) < 0.001,
				"Collision matches visible base / rail height")

	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await _capture(room, player)
	print("Jewelry stand smoke check: %s" % ("PASS" if _failures == 0 else "%d FAILURES" % _failures))
	quit(0 if _failures == 0 else 1)


func _capture(room: Node3D, player: CharacterBody3D) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	room.get_node("HUD").hide()
	player.hide()
	var camera := Camera3D.new()
	room.add_child(camera)
	camera.current = true
	camera.fov = 55.0
	var origin: Vector3 = (room.get_node("Props/JewelryStand") as Node3D).global_position
	var eye_offset: float = (player.get_node("Camera3D") as Camera3D).position.y - origin.y
	var views: Array[Vector3] = [Vector3(0, eye_offset, 1.35), Vector3(0.5, 1.8, 1.1), Vector3(2.4, eye_offset, 1.4)]
	var names: Array[String] = ["eye_level", "closeup", "approach"]
	for index: int in range(views.size()):
		camera.global_position = origin + views[index]
		camera.look_at(origin + Vector3(0, 0.13, 0))
		await process_frame
		await RenderingServer.frame_post_draw
		var screenshot: Image = root.get_texture().get_image()
		var path: String = "res://reports/jewelry/%s.png" % names[index]
		_check(screenshot.save_png(path) == OK, "Saved graphical verification: %s" % path)


func _inside_slit(point: Vector3) -> bool:
	return absf(point.x) < 0.17 and absf(point.z) < 0.02


func _ring_count(slots: Node3D) -> int:
	var count: int = 0
	for slot: Node in slots.get_children():
		count += slot.get_child_count()
	return count


func _meshes(node: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		result.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		result.append_array(_meshes(child))
	return result


func _materials(node: Node) -> int:
	var unique: Array[Material] = []
	for mesh: MeshInstance3D in _meshes(node):
		for surface: int in range(mesh.mesh.get_surface_count()):
			var material: Material = mesh.get_active_material(surface)
			if material != null and material not in unique:
				unique.append(material)
	return unique.size()


func _bounds(node: Node3D, relative_to: Node3D) -> AABB:
	var result := AABB()
	var first: bool = true
	for mesh: MeshInstance3D in _meshes(node):
		var local_transform: Transform3D = relative_to.global_transform.affine_inverse() * mesh.global_transform
		for surface: int in range(mesh.mesh.get_surface_count()):
			var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex: Vector3 in vertices:
				var point: Vector3 = local_transform * vertex
				if first:
					result = AABB(point, Vector3.ZERO)
					first = false
				else:
					result = result.expand(point)
	return result


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		_failures += 1
		push_error("FAIL: " + description)
