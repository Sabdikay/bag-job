extends RefCounted
## The physics ray chooses gameplay cover. Marks need a visible surface.

const FOOTPRINT_DIRECTIONS: Array[Vector2] = [
	Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
	Vector2(0.7071, 0.7071), Vector2(-0.7071, 0.7071),
	Vector2(0.7071, -0.7071), Vector2(-0.7071, -0.7071),
]


static func prepare(visual_root: Node) -> void:
	# Populate the engine's triangle caches while the level is loading.
	for part: MeshInstance3D in visual_root.find_children("*", "MeshInstance3D", true, false):
		if part.mesh != null:
			part.mesh.generate_triangle_mesh()


static func intersect(visual_root: Node, from: Vector3, to: Vector3) -> Dictionary:
	var parts := visual_root.find_children("*", "MeshInstance3D", true, false)
	if visual_root is MeshInstance3D:
		parts.push_front(visual_root)
	return intersect_parts(parts, from, to)


static func intersect_parts(parts: Array, from: Vector3, to: Vector3) -> Dictionary:
	var nearest: Dictionary = {}
	var distance := INF
	for part: MeshInstance3D in parts:
		if part.mesh == null or not is_drawn(part):
			continue
		var inverse := part.global_transform.affine_inverse()
		var local_from := inverse * from
		var local_to := inverse * to
		if not part.get_aabb().grow(0.001).intersects_segment(local_from, local_to):
			continue
		var surface := part.mesh.generate_triangle_mesh()
		if surface == null:
			continue
		var hit := surface.intersect_segment(local_from, local_to)
		if hit.is_empty():
			continue
		var point := part.to_global(hit.position)
		var candidate := from.distance_squared_to(point)
		if candidate >= distance:
			continue
		distance = candidate
		var normal := (inverse.basis.transposed() * (hit.normal as Vector3)).normalized()
		if normal.dot(to - from) > 0.0:
			normal = -normal
		nearest = {"position": point, "normal": normal, "mesh": part, "surface": surface}
	return nearest


static func is_drawn(part: MeshInstance3D) -> bool:
	return part.is_visible_in_tree() and part.transparency < 0.999 \
		and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


static func supported_radius(hit: Dictionary, tangent: Basis, max_radius: float) -> float:
	var part: MeshInstance3D = hit.mesh
	var surface: TriangleMesh = hit.surface
	var inverse := part.global_transform.affine_inverse()
	var center := inverse * (hit.position as Vector3)
	var normal: Vector3 = hit.normal
	var depth := inverse.basis * (normal * 0.002)
	var x_axis := inverse.basis * tangent.x
	var y_axis := inverse.basis * tangent.y
	for radius: float in [max_radius, max_radius * 0.5, max_radius * 0.25, max_radius * 0.125]:
		var supported := true
		for offset: Vector2 in FOOTPRINT_DIRECTIONS:
			var sample := center + (x_axis * offset.x + y_axis * offset.y) * radius
			var contact := surface.intersect_segment(sample + depth, sample - depth)
			if contact.is_empty():
				supported = false
				break
			var sample_normal := (inverse.basis.transposed() * (contact.normal as Vector3)).normalized()
			if absf(sample_normal.dot(normal)) < 0.95:
				supported = false
				break
		if supported:
			return radius
	return 0.0
