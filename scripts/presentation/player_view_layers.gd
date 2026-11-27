class_name PlayerViewLayers
extends RefCounted

## Body meshes hidden by the owner's camera still appear in mirrors and cast shadows.
const EXTERNAL_BODY := 1 << 19
const FIRST_PERSON := 1 << 18
const UPPER_BODY := 1 << 17
static var _waist_meshes: Dictionary[Mesh, ArrayMesh] = {}


static func set_head_layer(model: Node3D, layer_mask: int) -> void:
	const HEAD_MESH_NAMES: Array[StringName] = [
		&"CH_Head", &"CH_Eyes", &"CH_Hair", &"CH_Cap", &"CH_Face", &"CH_BalaclavaUp", &"CH_BalaclavaDown"
	]
	for mesh_name: StringName in HEAD_MESH_NAMES:
		var mesh := model.find_child(String(mesh_name), true, false) as GeometryInstance3D
		if mesh != null:
			mesh.layers = layer_mask


static func set_upper_body_layer(model: Node3D, layer_mask: int) -> void:
	for mesh_name: String in ["CH_TrackTop", "CH_Sweater", "CH_Hands"]:
		var mesh := model.find_child(mesh_name, true, false) as GeometryInstance3D
		if mesh != null:
			mesh.layers = layer_mask


static func add_waist_cover(pants: MeshInstance3D, skeleton: Skeleton3D) -> MeshInstance3D:
	var source := pants.mesh as ArrayMesh
	if not _waist_meshes.has(source):
		# CoolGuy's crouch drops the waist farther forward from the camera.
		var rise := Vector3(0, 0.22, -0.07) if pants.name == &"CH_Jeans" else Vector3(0, 0.105, -0.004)
		_waist_meshes[source] = _make_waist_mesh(source, rise)
	var cover := MeshInstance3D.new()
	cover.name = "FirstPersonWaist"
	cover.mesh = _waist_meshes[source]
	cover.skin = pants.skin
	cover.layers = FIRST_PERSON
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cover.hide()
	pants.add_child(cover)
	cover.skeleton = cover.get_path_to(skeleton)
	return cover


static func _make_waist_mesh(source: ArrayMesh, rise: Vector3) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride := 8 if source.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS else 4
	var bounds := source.get_aabb()
	var center := Vector3.UP * bounds.end.y + rise
	var unique: Dictionary[Vector2i, int] = {}
	for index: int in vertices.size():
		var point := vertices[index]
		if absf(point.y - bounds.end.y) < 0.0005:
			unique[Vector2i((Vector2(point.x, point.z) * 100000.0).round())] = index
	var rim := unique.values()
	if rim.size() < 3:
		return ArrayMesh.new()
	rim.sort_custom(func(a: int, b: int) -> bool:
		var left := vertices[a] - center
		var right := vertices[b] - center
		return atan2(left.z, left.x) < atan2(right.z, right.x))
	var mesh := SurfaceTool.new()
	if stride == 8:
		mesh.set_skin_weight_count(SurfaceTool.SKIN_8_WEIGHTS)
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(source.surface_get_material(0))
	# The edge follows the same skin weights as the top ring of the trousers.
	var center_vertex: int = rim.reduce(func(best: int, index: int) -> int:
		return index if absf(vertices[index].x) < absf(vertices[best].x) else best, rim[0])
	var ring_center := Vector3(0, bounds.end.y, -0.004)
	for index: int in rim.size():
		var start: int = rim[index]
		var end: int = rim[(index + 1) % rim.size()]
		var upper_start := center + (vertices[start] - ring_center) * 0.72
		var upper_end := center + (vertices[end] - ring_center) * 0.72
		var positions := PackedVector3Array([center, upper_start, upper_end,
			upper_start, vertices[start], vertices[end], upper_start, vertices[end], upper_end])
		var bindings: Array[int] = [center_vertex, start, end, start, start, end, start, end, end]
		for corner: int in positions.size():
			var source_vertex := bindings[corner]
			var point := positions[corner]
			var cap := corner < 3
			var normal := ((vertices[source_vertex] - ring_center).slide(Vector3.UP) + Vector3.UP * 0.18).normalized()
			mesh.set_normal(Vector3.UP if cap else normal)
			var uv := Vector2(point.x, point.z if cap else point.y)
			mesh.set_uv(uv * 4.0 + Vector2(0.5, 0.5))
			mesh.set_bones(bones.slice(source_vertex * stride, (source_vertex + 1) * stride))
			mesh.set_weights(weights.slice(source_vertex * stride, (source_vertex + 1) * stride))
			mesh.add_vertex(point)
	mesh.index()
	mesh.generate_tangents()
	return mesh.commit()
