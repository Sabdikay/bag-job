class_name HumanoidMeshProfile
extends RefCounted
## Bone-local convex envelopes from the actual skin, shared by identical models.
## Mesh triangles follow their dominant region; blended joints are approximated.

static var _cache: Dictionary = {}


static func build(skeleton: Skeleton3D, hitboxes: Array[DamageHitbox]) -> Dictionary:
	var meshes: Array[Node] = skeleton.get_parent().find_children("*", "MeshInstance3D", true, false)
	var key: String = ""
	for node: MeshInstance3D in meshes:
		if node.skin != null and node.mesh != null:
			key += str(node.mesh.get_instance_id()) + ":" + str(node.skin.get_instance_id()) + ":"
	for hitbox: DamageHitbox in hitboxes:
		key += str(hitbox.bone_index) + String(hitbox.bone_name) + ":"
	if _cache.has(key):
		return _cache[key]
	var regions: Dictionary = {}
	var points: Dictionary = {}
	var faces: Dictionary = {}
	for hitbox: DamageHitbox in hitboxes:
		regions[hitbox.bone_index] = hitbox.bone_name
		points[hitbox.bone_name] = []
		faces[hitbox.bone_name] = []
	for node: MeshInstance3D in meshes:
		if node.skin == null or node.mesh == null:
			continue
		# Animated props are not skin. Their helper bones would otherwise enlarge
		# body damage surfaces even when the prop moves or is scaled away.
		if String(node.name).begins_with("CH_Prop") or node.name in [&"CH_RingBox", &"CH_GuitarCase", &"CH_CaseLid", &"CH_CaseStrap"]:
			continue
		var skin: Skin = node.skin
		for surface: int in node.mesh.get_surface_count():
			var arrays: Array = node.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if bones.is_empty():
				continue
			var stride: int = floori(float(bones.size()) / float(vertices.size()))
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
				var bone: int = skeleton.find_bone(skin.get_bind_name(bind))
				if bone < 0:
					bone = skin.get_bind_bone(bind)
				if bone < 0:
					continue
				var region: int = bone
				var bone_name_text: String = skeleton.get_bone_name(region)
				if bone_name_text == "Chest":
					region = skeleton.find_bone("UpperChest")
				elif bone_name_text.ends_with("Shoulder"):
					region = skeleton.find_bone(bone_name_text.replace("Shoulder", "UpperArm"))
				while region >= 0 and not regions.has(region):
					region = skeleton.get_bone_parent(region)
				if region < 0:
					continue
				var rest_point: Vector3 = skeleton.get_bone_global_rest(bone) * skin.get_bind_pose(bind) * vertices[vertex]
				rest_vertices[vertex] = rest_point
				vertex_regions[vertex] = region
				var local_point: Vector3 = skeleton.get_bone_global_rest(region).affine_inverse() * rest_point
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
				var inverse: Transform3D = skeleton.get_bone_global_rest(region).affine_inverse()
				for corner: int in 3:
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
	_cache[key] = shapes
	return shapes
