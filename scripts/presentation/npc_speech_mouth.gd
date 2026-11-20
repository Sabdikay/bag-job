extends Node
## Text-timed speech on the cast's unrigged mouth/lip surfaces.
## Private blend shapes retain original skin weights, materials and animations.

var amount: float = 0.0
var speaking: bool = false
var _persona: Node3D
var _bindings: Array[Dictionary] = []
var _text: String = ""
var _duration: float = 0.0
var _elapsed: float = 0.0
var _phase: float = 0.0


func setup(persona: Node3D, maximum_opening: float = 0.012) -> void:
	_persona = persona
	for instance: MeshInstance3D in persona.find_children("*", "MeshInstance3D", true, false):
		var original := instance.mesh as ArrayMesh
		if original == null or original.get_blend_shape_count() > 0:
			continue
		var mouth := -1
		for surface: int in original.get_surface_count():
			if _material_name(original, surface) == "M_MouthLine":
				mouth = surface
		if mouth < 0:
			continue
		var mouth_vertices: PackedVector3Array = original.surface_get_arrays(mouth)[Mesh.ARRAY_VERTEX]
		var bounds := AABB(mouth_vertices[0], Vector3.ZERO)
		for point: Vector3 in mouth_vertices:
			bounds = bounds.expand(point)
		var fit := _fit_smile(mouth_vertices, bounds)
		var radius := 0.0005
		for point: Vector3 in mouth_vertices:
			radius = maxf(radius, absf(point.y - _smile_height(point.x, bounds, fit)))
		var opening := minf(maximum_opening, bounds.size.x * 0.28)
		var forward_offset := opening * 0.25
		# Some faces have a separately modelled lip bulge in their skin surface.
		# The dark opening must clear that bulge, without deforming the head.
		for surface: int in original.get_surface_count():
			if not _material_name(original, surface).begins_with("M_Skin"):
				continue
			var skin_vertices: PackedVector3Array = original.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for point: Vector3 in skin_vertices:
				if absf(point.x - bounds.get_center().x) < bounds.size.x * 0.45 and absf(point.y - bounds.get_center().y) < opening + 0.004:
					if point.z > bounds.end.z + 0.003:
						forward_offset = maxf(forward_offset, minf(0.018, point.z - bounds.position.z + 0.003))
		var private_mesh := ArrayMesh.new()
		private_mesh.add_blend_shape(&"SpeechOpen")
		private_mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		for surface: int in original.get_surface_count():
			var arrays := original.surface_get_arrays(surface)
			var vertices: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
			var material_name := _material_name(original, surface)
			if material_name in ["M_MouthLine", "M_Lips"]:
				for vertex: int in vertices.size():
					var point := vertices[vertex]
					var x := (point.x - bounds.get_center().x) / maxf(bounds.size.x * 0.5, 0.001)
					var falloff := sqrt(maxf(0.0, 1.0 - x * x))
					var distance := point.y - _smile_height(point.x, bounds, fit)
					var side := clampf(distance / radius, -1.0, 1.0)
					if material_name == "M_Lips":
						side = clampf(distance / (radius * 0.6), -1.0, 1.0)
					point.y += side * opening * falloff
					# Keep the opening just in front of the uncut bean-head skin;
					# otherwise its lower half can reveal skin instead of the mouth.
					point.z += forward_offset * falloff
					vertices[vertex] = point
			# Blend arrays contain only geometry attributes; bone/UV/index arrays
			# remain on the base surface and retain the imported skin binding.
			var target: Array = []
			target.resize(Mesh.ARRAY_MAX)
			target[Mesh.ARRAY_VERTEX] = vertices
			target[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
			target[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
			var flags: int = original.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			private_mesh.add_surface_from_arrays(original.surface_get_primitive_type(surface), arrays, [target], {}, flags)
			private_mesh.surface_set_material(surface, original.surface_get_material(surface))
			private_mesh.surface_set_name(surface, original.surface_get_name(surface))
		instance.mesh = private_mesh
		_bindings.append({"instance": instance, "original": original, "private": private_mesh})
		instance.set_blend_shape_value(0, 0.0)


func _material_name(mesh: ArrayMesh, surface: int) -> String:
	var material := mesh.surface_get_material(surface)
	return material.resource_name if material != null else ""


func _fit_smile(vertices: PackedVector3Array, bounds: AABB) -> Vector3:
	# Fit the existing curved mouth's centreline, so opening expands its tube
	# cross-section instead of stretching the whole smile away from the face.
	var sums := PackedFloat64Array([0, 0, 0, 0, 0])
	var rhs := Vector3.ZERO
	for point: Vector3 in vertices:
		var x := (point.x - bounds.get_center().x) / maxf(bounds.size.x * 0.5, 0.001)
		var y := point.y - bounds.get_center().y
		var power := 1.0
		for index: int in 5:
			sums[index] += power
			power *= x
		rhs += Vector3(y, x * y, x * x * y)
	var matrix := Basis(Vector3(sums[0], sums[1], sums[2]), Vector3(sums[1], sums[2], sums[3]), Vector3(sums[2], sums[3], sums[4]))
	return matrix.inverse() * rhs


func _smile_height(x_position: float, bounds: AABB, fit: Vector3) -> float:
	var x := (x_position - bounds.get_center().x) / maxf(bounds.size.x * 0.5, 0.001)
	return bounds.get_center().y + fit.x + fit.y * x + fit.z * x * x


func say(text: String, seconds: float) -> void:
	if text.strip_edges().is_empty() or seconds <= 0 or _persona.is_dead() or _persona.is_knocked_out():
		stop()
		return
	_text = text
	_duration = seconds
	_elapsed = 0
	_phase = float(text.hash() % 1000) * 0.01
	speaking = true


func _process(delta: float) -> void:
	if _persona == null:
		return
	if _persona.is_dead() or _persona.is_knocked_out():
		stop()
		return
	if not speaking and amount == 0.0:
		return
	var target := 0.0
	if speaking:
		_elapsed += delta
		speaking = _elapsed < _duration
		if speaking:
			var index := mini(_text.length() - 1, floori(_elapsed / _duration * _text.length()))
			var letter := _text.substr(index, 1).to_lower()
			if not letter in [" ", ".", ",", "!", "?", ";", ":", "—"]:
				var stress := 0.95 if letter in ["a", "e", "i", "o", "u", "y"] else 0.60
				if letter in ["m", "b", "p"]:
					stress = 0.0
				target = stress * (0.2 + 0.8 * absf(sin(_elapsed * TAU * 3.1 + _phase)))
	amount = move_toward(amount, target, delta * 10.0)
	_apply()


func stop() -> void:
	speaking = false
	amount = 0.0
	_apply()


func _apply() -> void:
	for binding: Dictionary in _bindings:
		var instance := binding.instance as MeshInstance3D
		if is_instance_valid(instance):
			instance.set_blend_shape_value(0, amount)


func _exit_tree() -> void:
	for binding: Dictionary in _bindings:
		var instance := binding.instance as MeshInstance3D
		if is_instance_valid(instance) and instance.mesh == binding.private:
			instance.mesh = binding.original
