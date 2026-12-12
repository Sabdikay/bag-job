extends RefCounted
## Closed, skinned sleeves shared by the body and camera rig. The imported jacket's separate
## shoulder panels can intersect or leave open edges in close-up weapon poses.

const AROUND := 24
const ALONG := 32
const CUFF_RING := 29
const CUSTOM_REST_FORMAT := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT


static func arm_binds(skin: Skin, skeleton: Skeleton3D) -> Dictionary[StringName, int]:
	var binds: Dictionary[StringName, int] = {}
	for index: int in skin.get_bind_count():
		var name := skin.get_bind_name(index)
		if name.is_empty() and skin.get_bind_bone(index) >= 0:
			name = skeleton.get_bone_name(skin.get_bind_bone(index))
		binds[name] = index
	return binds


static func build(skeleton: Skeleton3D, binds: Dictionary[StringName, int], cloth: Material, rib: Material,
		first_person: bool = false, cuff_radius: float = 0.041) -> ArrayMesh:
	var arrays := SleeveArrays.new()
	for side: String in ["Left", "Right"]:
		var upper := StringName(side + "UpperArm")
		var lower := StringName(side + "LowerArm")
		var hand := StringName(side + "Hand")
		_add_arm(arrays, skeleton, [upper, lower, hand], Vector3i(binds[upper], binds[lower], binds[hand]), first_person, cuff_radius)
	var mesh := ArrayMesh.new()
	for cuff: bool in [false, true]:
		var data := arrays.to_mesh_arrays(cuff)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, CUSTOM_REST_FORMAT)
		mesh.surface_set_material(mesh.get_surface_count() - 1, rib if cuff else cloth)
	return mesh


static func _add_arm(arrays: SleeveArrays, skeleton: Skeleton3D, chain: Array[StringName],
		binds: Vector3i, first_person: bool, cuff_radius: float = 0.041) -> void:
	var shoulder := skeleton.get_bone_global_rest(skeleton.find_bone(chain[0])).origin
	var elbow := skeleton.get_bone_global_rest(skeleton.find_bone(chain[1])).origin
	var wrist := skeleton.get_bone_global_rest(skeleton.find_bone(chain[2])).origin
	var axis := (wrist - shoulder).normalized()
	var up := Vector3.UP.slide(axis).normalized()
	var around := axis.cross(up)
	var start := shoulder - axis * 0.052
	# Terminate 1P sleeves just proximal to the wrist pivot so flexing fists cannot burst the cuff seam.
	var finish := (wrist - axis * 0.008) if first_person else (wrist + axis * 0.012)
	var length := start.distance_to(finish)
	var elbow_at := (elbow - start).dot(axis)
	var first := arrays.vertices.size()
	var start_radius := maxf(0.052, cuff_radius + 0.005) if first_person else 0.052

	for ring: int in range(ALONG + 1):
		var along := float(ring) / ALONG
		var distance := along * length
		var center := start.lerp(finish, along)
		var radius := lerpf(start_radius, cuff_radius, along)
		radius *= lerpf(0.66, 1.0, smoothstep(0.0, 0.13, along))
		if ring >= CUFF_RING:
			var cuff_taper := lerpf(0.99, 0.94 if first_person else 0.87, smoothstep(float(CUFF_RING) / ALONG, 1.0, along))
			radius *= cuff_taper
		var lower_weight := smoothstep(elbow_at - 0.065, elbow_at + 0.065, distance)
		# The camera cuff follows the forearm so a bent hand cannot fold it back over the wrist.
		var cuff_weight := 0.0 if first_person else smoothstep(length - 0.060, length - 0.006, distance)
		var weights := Vector3(1.0 - lower_weight, lower_weight - cuff_weight, cuff_weight)
		for segment: int in range(AROUND + 1):
			var fraction := float(segment) / AROUND
			var angle := fraction * TAU
			var outward := up * cos(angle) + around * sin(angle)
			arrays.add_vertex(center + outward * radius, outward, axis,
				Vector2(distance, fraction * TAU * 0.046) / 0.18, binds, weights)

	var stride := AROUND + 1
	for ring: int in ALONG:
		var indices := arrays.cloth_indices if ring < CUFF_RING else arrays.rib_indices
		for segment: int in AROUND:
			var corner := first + ring * stride + segment
			indices.append_array([corner, corner + stride, corner + 1, corner + 1, corner + stride, corner + stride + 1])
		if ring < CUFF_RING:
			arrays.cloth_indices = indices
		else:
			arrays.rib_indices = indices

	var shoulder_cap := arrays.vertices.size()
	arrays.add_vertex(start, -axis, up, Vector2.ZERO, binds, Vector3(1.0, 0.0, 0.0))
	var cuff_cap := arrays.vertices.size()
	var cuff_weights := Vector3(0.0, 1.0, 0.0) if first_person else Vector3(0.0, 0.0, 1.0)
	arrays.add_vertex(finish, axis, up, Vector2.ZERO, binds, cuff_weights)
	var last := first + ALONG * stride
	for segment: int in AROUND:
		arrays.cloth_indices.append_array([shoulder_cap, first + segment, first + segment + 1])
		arrays.rib_indices.append_array([cuff_cap, last + segment + 1, last + segment])


class SleeveArrays:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uv := PackedVector2Array()
	var rest := PackedFloat32Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var cloth_indices := PackedInt32Array()
	var rib_indices := PackedInt32Array()

	func add_vertex(point: Vector3, normal: Vector3, tangent: Vector3, texcoord: Vector2,
			binds: Vector3i, blend: Vector3) -> void:
		vertices.push_back(point)
		normals.push_back(normal)
		tangents.append_array([tangent.x, tangent.y, tangent.z, -1.0])
		uv.push_back(texcoord)
		rest.append_array([point.x, point.y, point.z])
		bones.append_array([binds.x, binds.y, binds.z, 0])
		weights.append_array([blend.x, blend.y, blend.z, 0.0])

	func to_mesh_arrays(cuff: bool) -> Array:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = vertices
		data[Mesh.ARRAY_NORMAL] = normals
		data[Mesh.ARRAY_TANGENT] = tangents
		data[Mesh.ARRAY_TEX_UV] = uv
		data[Mesh.ARRAY_CUSTOM0] = rest
		data[Mesh.ARRAY_BONES] = bones
		data[Mesh.ARRAY_WEIGHTS] = weights
		data[Mesh.ARRAY_INDEX] = rib_indices if cuff else cloth_indices
		return data
