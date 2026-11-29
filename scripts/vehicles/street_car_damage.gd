class_name StreetCarDamage
extends Node3D
## Imported panels are queried separately from the chassis used for driving.

const Surface := preload("res://scripts/presentation/bullet_impact_surface.gd")
const Plume := preload("res://scripts/presentation/smoking_plume.gd")
const MAX_HEALTH := 100.0
const GLASS := &"M_Glass"
const GRENADE_LAYER := 1 << 4

var health := MAX_HEALTH
var destroyed := false
var panes: Dictionary[StringName, MeshInstance3D] = {}
var _car: StreetCar
var _shell: Array[MeshInstance3D] = []
var _pane_shapes: Dictionary[MeshInstance3D, CollisionShape3D] = {}


func setup(vehicle: StreetCar) -> void:
	_car = vehicle
	for part: MeshInstance3D in vehicle.visuals.model.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part is StreetCarMirror:
			continue
		_split_glass(part)
		part.mesh.generate_triangle_mesh()
		_shell.append(part)
		if part.name in [&"Body", &"Interior"] or part.name.begins_with("Door_"):
			_add_grenade_collision(part)
	for pane: MeshInstance3D in panes.values():
		_pane_shapes[pane] = _add_grenade_collision(pane)


func _add_grenade_collision(part: MeshInstance3D) -> CollisionShape3D:
	var collider := AnimatableBody3D.new()
	collider.collision_layer = GRENADE_LAYER
	collider.collision_mask = 0
	collider.sync_to_physics = false
	var collision := CollisionShape3D.new()
	var surface := part.mesh.create_trimesh_shape()
	surface.backface_collision = true
	collision.shape = surface
	collider.add_child(collision)
	part.add_child(collider)
	return collision


func _split_glass(part: MeshInstance3D) -> void:
	var source := part.mesh as ArrayMesh
	if source == null:
		return
	var glass_index := -1
	for index: int in source.get_surface_count():
		var material := source.surface_get_material(index)
		if material != null and material.resource_name == GLASS:
			glass_index = index
			break
	if glass_index < 0:
		return
	var solid := ArrayMesh.new()
	for index: int in source.get_surface_count():
		if index == glass_index:
			continue
		solid.add_surface_from_arrays(source.surface_get_primitive_type(index), source.surface_get_arrays(index))
		solid.surface_set_material(solid.get_surface_count() - 1, part.get_active_material(index))
	var glass_material := part.get_active_material(glass_index)
	var arrays := source.surface_get_arrays(glass_index)
	if part.name == &"Body":
		_add_pane(part, &"Windshield", arrays, glass_material, 1)
		_add_pane(part, &"RearGlass", arrays, glass_material, -1)
	else:
		_add_pane(part, StringName(String(part.name).trim_prefix("Door_")), arrays, glass_material)
	part.mesh = solid
	for index: int in solid.get_surface_count():
		part.set_surface_override_material(index, null)


func _add_pane(parent_mesh: MeshInstance3D, label: StringName, arrays: Array,
		material: Material, end: int = 0) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
		else PackedInt32Array(range(vertices.size()))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for triangle: int in range(0, indices.size(), 3):
		var z := vertices[indices[triangle]].z + vertices[indices[triangle + 1]].z + vertices[indices[triangle + 2]].z
		if end != 0 and z * end < 0.0:
			continue
		# The front-door glass surface also contains the imported cruiser
		# mirror face. The live mirror meshes replace those outward triangles.
		var side := 1.0 if label == &"FL" else -1.0
		if label in [&"FL", &"FR"] and side * vertices[indices[triangle]].x > 0.07:
			continue
		for corner: int in range(triangle, triangle + 3):
			var vertex := indices[corner]
			surface.set_normal(normals[vertex])
			surface.add_vertex(vertices[vertex])
	var pane := MeshInstance3D.new()
	pane.name = label
	pane.mesh = surface.commit()
	pane.mesh.generate_triangle_mesh()
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_mesh.add_child(pane)
	panes[label] = pane


func trace(from: Vector3, to: Vector3, glass_hits: Array[Dictionary]) -> Dictionary:
	if not AABB(Vector3(-1.35, -0.15, -2.7), Vector3(2.7, 2.5, 5.4)).intersects_segment(_car.to_local(from), _car.to_local(to)):
		return {}
	for pane: MeshInstance3D in panes.values():
		if not pane.visible:
			continue
		var glass := Surface.intersect_parts([pane], from, to)
		if not glass.is_empty():
			glass["collider"] = _car
			glass["vehicle_pane"] = pane
			glass_hits.append(glass)
	var hit := Surface.intersect_parts(_shell, from, to)
	if not hit.is_empty():
		hit["collider"] = _car
	return hit


func break_pane(pane: MeshInstance3D, blast_origin := Vector3.INF, play_sound := true) -> void:
	if not pane.visible or not multiplayer.is_server():
		return
	pane.hide()
	if _pane_shapes.has(pane):
		_pane_shapes[pane].set_deferred(&"disabled", true)
	var bounds := pane.get_aabb()
	var pose := pane.global_transform
	pose.origin = pane.to_global(bounds.get_center())
	AuirelGlassShards.burst_at(self, pose, bounds.size, 15 if blast_origin.is_finite() else 25, blast_origin, play_sound)


func contains_cabin(point: Vector3) -> bool:
	var cabin := _car.get_node("Cabin") as CollisionShape3D
	var size := (cabin.shape as BoxShape3D).size
	var local := cabin.to_local(point)
	return absf(local.x) <= size.x * 0.5 + 0.05 and absf(local.z) <= size.z * 0.5 + 0.09 \
		and local.y >= 0.18 - cabin.position.y and local.y < size.y * 0.5 - 0.04


func closest_body_point(point: Vector3) -> Vector3:
	var closest := Vector3.INF
	var distance := INF
	for shape_path: NodePath in [^"LowerBody", ^"Cabin"]:
		var body := _car.get_node(shape_path) as CollisionShape3D
		var half_size := (body.shape as BoxShape3D).size * 0.5
		var candidate := body.to_global(body.to_local(point).clamp(-half_size, half_size))
		var squared := point.distance_squared_to(candidate)
		if squared < distance:
			closest = candidate
			distance = squared
	return closest


func destroy_from_frag(origin: Vector3) -> void:
	if destroyed or not multiplayer.is_server():
		return
	destroyed = true
	take_damage(MAX_HEALTH)
	var play_glass_sound := true
	for pane: MeshInstance3D in panes.values():
		if pane.visible:
			break_pane(pane, origin, play_glass_sound)
			play_glass_sound = false
	for part: MeshInstance3D in _shell:
		if part.name != &"Body" and not part.name.begins_with("Door_"):
			continue
		for index: int in part.mesh.get_surface_count():
			var original := part.get_active_material(index) as BaseMaterial3D
			if original == null:
				continue
			var charred := original.duplicate() as BaseMaterial3D
			charred.albedo_color *= Color(0.35, 0.31, 0.29)
			charred.roughness = 0.90
			charred.emission_enabled = false
			part.set_surface_override_material(index, charred)


func take_damage(amount: float) -> void:
	if health <= 0.0 or not multiplayer.is_server():
		return
	var before := health
	health = maxf(0.0, health - amount)
	if before > 40.0 and health <= 40.0:
		_start_smoke()
	if health <= 0.0:
		_car.stop_engine()


func _start_smoke() -> void:
	var smoke := Plume.new()
	var noise := NoiseTexture2D.new()
	noise.width = 64
	noise.height = 64
	noise.noise = FastNoiseLite.new()
	smoke.configure(1, noise)
	smoke.position = Vector3(0, 0.95, 1.45)
	smoke.scale_amount_min = 2.0
	smoke.scale_amount_max = 4.6
	smoke.initial_velocity_min = 0.14
	smoke.initial_velocity_max = 0.52
	add_child(smoke)
	smoke.emitting = true
