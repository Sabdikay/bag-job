class_name HumanoidMeshProfile
extends RefCounted
## Bone-local convex envelopes from the actual skin, shared by identical models.
## Mesh triangles follow their dominant region; blended joints are approximated.

static var _cache: Dictionary = {}


static func _resource_key(res: Resource) -> String:
	if res == null:
		return "0"
	if not res.resource_path.is_empty():
		return res.resource_path
	return str(res.get_instance_id())


static func _is_hittable_mesh(node: MeshInstance3D) -> bool:
	return node.skin != null and node.mesh != null and node.layers != PlayerViewLayers.FIRST_PERSON \
		and node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


static func build(skeleton: Skeleton3D, hitboxes: Array[DamageHitbox]) -> Dictionary:
	var meshes: Array[Node] = skeleton.get_parent().find_children("*", "MeshInstance3D", true, false)
	var key: String = ""
	for node: MeshInstance3D in meshes:
		if _is_hittable_mesh(node):
			key += "%s:%s:%s:" % [_resource_key(node.mesh), _resource_key(node.skin), skeleton.get_path_to(node)]
	for hitbox: DamageHitbox in hitboxes:
		key += str(hitbox.bone_index) + String(hitbox.bone_name) + ":"
	if _cache.has(key):
		return _cache[key]
	var regions: Dictionary = {}
	var region_inverses: Dictionary[int, Transform3D] = {}
	var points: Dictionary = {}
	var faces: Dictionary = {}
	var skin_faces: Dictionary = {}
	var skin_sources: Array[Dictionary] = []
	for hitbox: DamageHitbox in hitboxes:
		regions[hitbox.bone_index] = hitbox.bone_name
		if hitbox.bone_index >= 0:
			region_inverses[hitbox.bone_index] = skeleton.get_bone_global_rest(hitbox.bone_index).affine_inverse()
		points[hitbox.bone_name] = []
		faces[hitbox.bone_name] = []
		skin_faces[hitbox.bone_name] = []
	for node: MeshInstance3D in meshes:
		if not _is_hittable_mesh(node):
			continue
		# Animated props are not skin. Their helper bones would otherwise enlarge
		# body damage surfaces even when the prop moves or is scaled away.
		if String(node.name).begins_with("CH_Prop") or node.name in [&"CH_RingBox", &"CH_GuitarCase", &"CH_CaseLid", &"CH_CaseStrap"]:
			continue
		var skin: Skin = node.skin
		var bind_regions := PackedInt32Array()
		var bind_bones := PackedInt32Array()
		var bind_poses: Array[Transform3D] = []
		bind_bones.resize(skin.get_bind_count())
		bind_poses.resize(skin.get_bind_count())
		bind_regions.resize(skin.get_bind_count())
		bind_regions.fill(-1)
		var rest_from_skin: Array[Transform3D] = []
		rest_from_skin.resize(skin.get_bind_count())
		for bind: int in skin.get_bind_count():
			var bone := skeleton.find_bone(skin.get_bind_name(bind))
			if bone < 0:
				bone = skin.get_bind_bone(bind)
			bind_bones[bind] = bone
			bind_poses[bind] = skin.get_bind_pose(bind)
			if bone < 0:
				continue
			var region := _find_region(skeleton, bone, regions)
			if region < 0:
				continue
			bind_regions[bind] = region
			rest_from_skin[bind] = skeleton.get_bone_global_rest(bone) * skin.get_bind_pose(bind)
		for surface: int in node.mesh.get_surface_count():
			var arrays: Array = node.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if bones.is_empty():
				continue
			var stride: int = floori(float(bones.size()) / float(vertices.size()))
			var source_index := skin_sources.size()
			skin_sources.append({"vertices": vertices, "bones": bones, "weights": weights,
				"bind_bones": bind_bones, "bind_poses": bind_poses, "stride": stride,
				"path": skeleton.get_path_to(node)})
			var rest_vertices := PackedVector3Array()
			rest_vertices.resize(vertices.size())
			var vertex_regions := PackedInt32Array()
			vertex_regions.resize(vertices.size())
			vertex_regions.fill(-1)
			for vertex: int in vertices.size():
				var strongest: int = vertex * stride
				for weight: int in range(1, stride):
					if weights[vertex * stride + weight] > weights[strongest]:
						strongest = vertex * stride + weight
				var bind: int = bones[strongest]
				var region: int = bind_regions[bind]
				if region < 0:
					continue
				var rest_point: Vector3 = rest_from_skin[bind] * vertices[vertex]
				rest_vertices[vertex] = rest_point
				vertex_regions[vertex] = region
				var local_point: Vector3 = region_inverses[region] * rest_point
				var region_points: Array = points[regions[region]]
				region_points.append(local_point)
				points[regions[region]] = region_points
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				indices.resize(vertices.size())
				for index: int in vertices.size():
					indices[index] = index
			for triangle: int in range(0, indices.size(), 3):
				var region: int = vertex_regions[indices[triangle]]
				if vertex_regions[indices[triangle + 1]] == vertex_regions[indices[triangle + 2]]:
					region = vertex_regions[indices[triangle + 1]]
				if region < 0:
					continue
				var region_faces: Array = faces[regions[region]]
				var source_faces: Array = skin_faces[regions[region]]
				var inverse := region_inverses[region]
				source_faces.append(source_index)
				for corner: int in 3:
					source_faces.append(indices[triangle + corner])
					region_faces.append(inverse * rest_vertices[indices[triangle + corner]])
	var shapes: Dictionary = {}
	for bone_name_text: StringName in points:
		var vertices := PackedVector3Array(points[bone_name_text])
		if vertices.size() < 4:
			continue
		var shape := ConvexPolygonShape3D.new()
		shape.points = vertices
		# Keep only hull vertices instead of thousands of interior mesh vertices.
		var hull: ArrayMesh = shape.get_debug_mesh()
		if hull != null and hull.get_surface_count() > 0:
			shape.points = hull.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		shapes[bone_name_text] = shape
		var triangle_vertices := PackedVector3Array(faces[bone_name_text])
		if triangle_vertices.size() < 3:
			continue
		var triangle_arrays: Array = []
		triangle_arrays.resize(Mesh.ARRAY_MAX)
		triangle_arrays[Mesh.ARRAY_VERTEX] = triangle_vertices
		var triangle_source := ArrayMesh.new()
		triangle_source.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, triangle_arrays)
		var surface := triangle_source.generate_triangle_mesh()
		if surface != null:
			shape.set_meta("hit_surface", surface)
			shape.set_meta("hit_bounds", triangle_source.get_aabb().grow(0.001))
			shape.set_meta("hit_faces", triangle_vertices)
			var references := PackedInt32Array(skin_faces[bone_name_text])
			shape.set_meta("hit_skin_faces", references)
			shape.set_meta("hit_skin_chunks", _build_skin_chunks(triangle_vertices, references, skin_sources))
			shape.set_meta("hit_skin_sources", skin_sources)
	_cache[key] = shapes
	return shapes


static func _build_skin_chunks(triangles: PackedVector3Array, faces: PackedInt32Array,
		sources: Array[Dictionary]) -> Array:
	const CELL_SIZE := 0.065
	var cells: Dictionary[Vector3i, Dictionary] = {}
	for face in range(0, faces.size(), 4):
		var first := (face >> 2) * 3
		var center := (triangles[first] + triangles[first + 1] + triangles[first + 2]) / 3.0
		var cell := Vector3i((center / CELL_SIZE).floor())
		if not cells.has(cell):
			cells[cell] = {"faces": [], "bounds": {}, "rest_bounds": AABB(triangles[first], Vector3.ZERO)}
		var chunk := cells[cell]
		chunk.faces.append(face)
		var rest_bounds: AABB = chunk.rest_bounds
		chunk.rest_bounds = rest_bounds.expand(triangles[first]).expand(triangles[first + 1]).expand(triangles[first + 2])
		var bounds: Dictionary = chunk.bounds
		var source := sources[faces[face]]
		for corner in 3:
			var index := faces[face + corner + 1]
			for offset in range(index * source.stride, (index + 1) * source.stride):
				if source.weights[offset] <= 0.0:
					continue
				var bind: int = source.bones[offset]
				var bone: int = source.bind_bones[bind]
				if bone < 0:
					continue
				var point: Vector3 = source.bind_poses[bind] * source.vertices[index]
				bounds[bone] = (bounds[bone] as AABB).expand(point) if bounds.has(bone) else AABB(point, Vector3.ZERO)
	return cells.values()


static func _find_region(skeleton: Skeleton3D, bone: int, regions: Dictionary) -> int:
	var region := bone
	var bone_name := String(skeleton.get_bone_name(bone))
	if bone_name == "Chest":
		region = skeleton.find_bone("UpperChest")
	elif bone_name.ends_with("Shoulder"):
		region = skeleton.find_bone(bone_name.replace("Shoulder", "UpperArm"))
	while region >= 0 and not regions.has(region):
		region = skeleton.get_bone_parent(region)
	return region
