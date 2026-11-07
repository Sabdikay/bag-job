extends RefCounted

const SLEEVE_BONES: Array[StringName] = [
	&"LeftUpperArm", &"LeftLowerArm", &"LeftHand",
	&"RightUpperArm", &"RightLowerArm", &"RightHand",
]


static func sleeves(source: MeshInstance3D, skeleton: Skeleton3D) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var source_mesh := source.mesh as ArrayMesh
	var skin := source.skin
	if source_mesh == null or skin == null:
		return mesh
	var sleeve_bindings := PackedByteArray()
	sleeve_bindings.resize(skin.get_bind_count())
	for bind_index in skin.get_bind_count():
		var bone_name := skin.get_bind_name(bind_index)
		if bone_name.is_empty():
			var bone_index := skin.get_bind_bone(bind_index)
			if bone_index < 0 or bone_index >= skeleton.get_bone_count():
				continue
			bone_name = StringName(skeleton.get_bone_name(bone_index))
		sleeve_bindings[bind_index] = 1 if bone_name in SLEEVE_BONES else 0
	for surface_index in source_mesh.get_surface_count():
		var arrays := source_mesh.surface_get_arrays(surface_index)
		var flags := source_mesh.surface_get_format(surface_index) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		var weights_per_vertex := 8 if flags else 4
		var sleeve_indices := _filter_triangles(arrays, sleeve_bindings, weights_per_vertex)
		if sleeve_indices.is_empty():
			continue
		# Keep the original vertex attributes and skin bind indices intact.
		arrays[Mesh.ARRAY_INDEX] = sleeve_indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		mesh.surface_set_material(mesh.get_surface_count() - 1, source.get_active_material(surface_index))
	return mesh


static func _filter_triangles(arrays: Array, sleeve_bindings: PackedByteArray, weights_per_vertex: int) -> PackedInt32Array:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var sleeve_vertices := PackedByteArray()
	sleeve_vertices.resize(vertices.size())
	for vertex_index in vertices.size():
		var arm_weight: float = 0.0
		var first_weight := vertex_index * weights_per_vertex
		for weight_index in range(first_weight, first_weight + weights_per_vertex):
			if sleeve_bindings[bones[weight_index]]:
				arm_weight += weights[weight_index]
		sleeve_vertices[vertex_index] = 1 if arm_weight >= 0.5 else 0
	var sleeve_indices := PackedInt32Array()
	for index in range(0, indices.size(), 3):
		var a := indices[index]
		var b := indices[index + 1]
		var c := indices[index + 2]
		if sleeve_vertices[a] and sleeve_vertices[b] and sleeve_vertices[c]:
			sleeve_indices.append(a)
			sleeve_indices.append(b)
			sleeve_indices.append(c)
	return sleeve_indices
