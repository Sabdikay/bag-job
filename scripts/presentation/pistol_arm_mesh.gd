extends SkeletonModifier3D
## Builds the viewmodel sleeves and preserves volume where the arm bones meet.

const SLEEVE_BONES: Array[StringName] = [
	&"LeftUpperArm", &"LeftLowerArm", &"LeftHand",
	&"RightUpperArm", &"RightLowerArm", &"RightHand",
]

class Elbow:
	var lower_arm: int
	var bend_bone: int
	var upper_bind: int
	var lower_bind: int
	var bend_bind: int

var _elbows: Array[Elbow] = []


func build_sleeves(source: MeshInstance3D, skeleton: Skeleton3D, skin: Skin) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var source_mesh := source.mesh as ArrayMesh
	if source_mesh == null or skin == null:
		return mesh
	var sleeve_bindings := PackedByteArray()
	var bindings_by_name: Dictionary[StringName, int] = {}
	sleeve_bindings.resize(skin.get_bind_count())
	for bind_index in skin.get_bind_count():
		var bone_name := skin.get_bind_name(bind_index)
		if bone_name.is_empty():
			var bone_index := skin.get_bind_bone(bind_index)
			if bone_index < 0 or bone_index >= skeleton.get_bone_count():
				continue
			bone_name = StringName(skeleton.get_bone_name(bone_index))
		sleeve_bindings[bind_index] = 1 if bone_name in SLEEVE_BONES else 0
		bindings_by_name[bone_name] = bind_index
	for side in ["Left", "Right"]:
		var upper_name := StringName(side + "UpperArm")
		var lower_name := StringName(side + "LowerArm")
		if not bindings_by_name.has(upper_name) or not bindings_by_name.has(lower_name):
			continue
		var elbow := Elbow.new()
		elbow.lower_arm = skeleton.find_bone(lower_name)
		elbow.upper_bind = bindings_by_name[upper_name]
		elbow.lower_bind = bindings_by_name[lower_name]
		elbow.bend_bone = skeleton.get_bone_count()
		skeleton.add_bone(side + "SleeveBend")
		skeleton.set_bone_parent(elbow.bend_bone, skeleton.get_bone_parent(elbow.lower_arm))
		skeleton.set_bone_rest(elbow.bend_bone, skeleton.get_bone_rest(elbow.lower_arm))
		skeleton.reset_bone_pose(elbow.bend_bone)
		elbow.bend_bind = skin.get_bind_count()
		skin.add_bind(elbow.bend_bone, skin.get_bind_pose(elbow.lower_bind))
		_elbows.append(elbow)
	for surface_index in source_mesh.get_surface_count():
		var arrays := source_mesh.surface_get_arrays(surface_index)
		var flags := source_mesh.surface_get_format(surface_index) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		var weights_per_vertex := 8 if flags else 4
		var sleeve_indices := _filter_triangles(arrays, sleeve_bindings, weights_per_vertex)
		if sleeve_indices.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = sleeve_indices
		_apply_elbow_weights(arrays, weights_per_vertex)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		mesh.surface_set_material(mesh.get_surface_count() - 1, source.get_active_material(surface_index))
	return mesh


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	for elbow in _elbows:
		var rest := skeleton.get_bone_rest(elbow.lower_arm).basis.get_rotation_quaternion()
		var bent := skeleton.get_bone_pose_rotation(elbow.lower_arm)
		skeleton.set_bone_pose_rotation(elbow.bend_bone, rest.slerp(bent, 0.5))
		skeleton.set_bone_pose_position(elbow.bend_bone, skeleton.get_bone_pose_position(elbow.lower_arm))


func _apply_elbow_weights(arrays: Array, weights_per_vertex: int) -> void:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	for elbow in _elbows:
		for first in range(0, bones.size(), weights_per_vertex):
			var upper := -1
			var lower := -1
			for index in range(first, first + weights_per_vertex):
				if bones[index] == elbow.upper_bind and weights[index] > 0.0:
					upper = index
				elif bones[index] == elbow.lower_bind and weights[index] > 0.0:
					lower = index
			if upper == -1 or lower == -1:
				continue
			# Move an equal share from each arm bone to the half-angle bone.
			# Reuse the smaller slot to keep the original weight count and sum.
			var smaller := upper if weights[upper] < weights[lower] else lower
			var larger := lower if smaller == upper else upper
			weights[larger] -= weights[smaller]
			weights[smaller] *= 2.0
			bones[smaller] = elbow.bend_bind
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights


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
