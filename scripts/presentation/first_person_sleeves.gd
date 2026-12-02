class_name FirstPersonSleeves
extends MeshInstance3D
## Skinned sleeve geometry for first-person body-arm actions when the upper torso is culled.

const RobberSleeveMesh := preload("res://scripts/presentation/robber_sleeve_mesh.gd")
const SLEEVE_BONES: Array[StringName] = [
	&"LeftUpperArm", &"LeftLowerArm", &"LeftHand",
	&"RightUpperArm", &"RightLowerArm", &"RightHand",
]
const ARM_WEIGHT_THRESHOLD := 0.5
const TUCK_END_RATIO := 0.68

static var _sleeve_meshes: Dictionary[int, WeakRef] = {}


## Builds or reuses the first-person sleeve child mesh for `garment` bound to `rig`.
static func from_garment(garment: MeshInstance3D, rig: Skeleton3D, tracksuit: bool) -> FirstPersonSleeves:
	if garment == null or rig == null or garment.mesh == null or garment.skin == null:
		return null
	var sleeves_mesh := _get_or_build_mesh(garment, rig, tracksuit)
	if sleeves_mesh == null or sleeves_mesh.get_surface_count() == 0:
		return null
	var sleeves := FirstPersonSleeves.new()
	sleeves.name = &"FirstPersonSleeves"
	sleeves.mesh = sleeves_mesh
	sleeves.skin = garment.skin
	sleeves.layers = PlayerViewLayers.FIRST_PERSON
	sleeves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sleeves.visible = false
	garment.add_child(sleeves)
	sleeves.skeleton = sleeves.get_path_to(rig)
	return sleeves


static func _get_or_build_mesh(garment: MeshInstance3D, rig: Skeleton3D, tracksuit: bool) -> ArrayMesh:
	var source := garment.mesh as ArrayMesh
	if source == null:
		return null
	var cache_key := source.get_instance_id()
	if _sleeve_meshes.has(cache_key):
		var cached := _sleeve_meshes[cache_key].get_ref() as ArrayMesh
		if cached != null:
			return cached

	var left_sh_idx := rig.find_bone(&"LeftUpperArm")
	var right_sh_idx := rig.find_bone(&"RightUpperArm")
	var left_el_idx := rig.find_bone(&"LeftLowerArm")
	var right_el_idx := rig.find_bone(&"RightLowerArm")
	if left_sh_idx < 0 or right_sh_idx < 0 or left_el_idx < 0 or right_el_idx < 0:
		return null

	var sleeve_binds := _build_sleeve_bind_mask(garment.skin, rig)
	var left_shoulder: Vector3 = rig.get_bone_global_rest(left_sh_idx).origin
	var right_shoulder: Vector3 = rig.get_bone_global_rest(right_sh_idx).origin
	var left_elbow: Vector3 = rig.get_bone_global_rest(left_el_idx).origin
	var right_elbow: Vector3 = rig.get_bone_global_rest(right_el_idx).origin

	var built := ArrayMesh.new()
	var start_surface: int = maxi(0, source.get_surface_count() - 2) if tracksuit else 0
	for surface_idx: int in range(start_surface, source.get_surface_count()):
		var arrays: Array = source.surface_get_arrays(surface_idx)
		var fmt: int = source.surface_get_format(surface_idx)
		var flags: int = fmt & (
			Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		)
		var stride: int = 8 if (fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) != 0 else 4
		if not tracksuit:
			var kept := _filter_arm_triangles(arrays, sleeve_binds, stride)
			if kept.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = kept
		_tuck_shoulders(arrays, left_shoulder, right_shoulder, left_elbow, right_elbow)
		built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		built.surface_set_material(built.get_surface_count() - 1, garment.get_active_material(surface_idx))

	_sleeve_meshes[cache_key] = weakref(built)
	return built


static func _build_sleeve_bind_mask(garment_skin: Skin, rig: Skeleton3D) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(garment_skin.get_bind_count())
	var binds: Dictionary[StringName, int] = RobberSleeveMesh.arm_binds(garment_skin, rig)
	for bone_name: StringName in SLEEVE_BONES:
		var bind_idx: int = binds.get(bone_name, -1)
		if bind_idx >= 0 and bind_idx < mask.size():
			mask[bind_idx] = 1
	return mask


static func _filter_arm_triangles(arrays: Array, sleeve_binds: PackedByteArray, stride: int) -> PackedInt32Array:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var arm_vert := PackedByteArray()
	arm_vert.resize(verts.size())
	for vi: int in verts.size():
		var arm_weight := 0.0
		var base: int = vi * stride
		for slot: int in stride:
			var bind_idx: int = bones[base + slot]
			if bind_idx >= 0 and bind_idx < sleeve_binds.size() and sleeve_binds[bind_idx] != 0:
				arm_weight += weights[base + slot]
		arm_vert[vi] = 1 if arm_weight >= ARM_WEIGHT_THRESHOLD else 0

	var filtered := PackedInt32Array()
	for i: int in range(0, indices.size(), 3):
		var a: int = indices[i]
		var b: int = indices[i + 1]
		var c: int = indices[i + 2]
		if arm_vert[a] != 0 and arm_vert[b] != 0 and arm_vert[c] != 0:
			filtered.append_array([a, b, c])
	return filtered


## Smoothly narrows and tucks the upper-arm cap inward so it exits inside FirstPersonTorso without bulging out at the shoulders.
static func _tuck_shoulders(
	arrays: Array,
	left_shoulder: Vector3,
	right_shoulder: Vector3,
	left_elbow: Vector3,
	right_elbow: Vector3
) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for vi: int in verts.size():
		var point: Vector3 = verts[vi]
		var left_side := point.distance_squared_to(left_shoulder) <= point.distance_squared_to(right_shoulder)
		var shoulder: Vector3 = left_shoulder if left_side else right_shoulder
		var elbow: Vector3 = left_elbow if left_side else right_elbow
		var arm_len := shoulder.distance_to(elbow)
		if arm_len <= 0.0001:
			continue
		var arm_dir := (elbow - shoulder) / arm_len
		var along := (point - shoulder).dot(arm_dir)
		var tuck := 1.0 - smoothstep(-0.06, arm_len * TUCK_END_RATIO, along)
		if tuck <= 0.0:
			continue
		var axis_point := shoulder + arm_dir * maxf(along, 0.0)
		var radial := point - axis_point
		point = axis_point + radial * lerpf(1.0, 0.30, tuck)
		point.x = lerpf(point.x, signf(shoulder.x) * 0.035, tuck * 0.88)
		point.y -= 0.095 * tuck
		point.z -= 0.095 * tuck
		verts[vi] = point
	arrays[Mesh.ARRAY_VERTEX] = verts
