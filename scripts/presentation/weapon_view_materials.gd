class_name WeaponViewMaterials
extends RefCounted
## Private material instances keep camera depth adjustments off world models.

const DEPTH_PARAMETER := &"z_clip_scale"

var _copies: Dictionary[Material, Material] = {}
# Reload effects can free a mesh before the weapon is put away.
var _originals: Dictionary[int, Array] = {}
var _scale := 1.0


func bind(part: MeshInstance3D) -> void:
	var part_id := part.get_instance_id()
	if part.mesh == null or _originals.has(part_id):
		return
	var original: Array[Material] = [part.material_override]
	if _supports_view_depth(part.material_override):
		part.material_override = _view_material(part.material_override)
	elif part.material_override == null:
		for i in part.mesh.get_surface_count():
			original.append(part.get_surface_override_material(i))
			var material := part.get_active_material(i)
			if _supports_view_depth(material):
				part.set_surface_override_material(i, _view_material(material))
	_originals[part_id] = original


func _supports_view_depth(material: Material) -> bool:
	return material is BaseMaterial3D or (material is ShaderMaterial and material.get_shader_parameter(DEPTH_PARAMETER) != null)


func _view_material(source: Material) -> Material:
	if not _copies.has(source):
		var copy := source.duplicate() as Material
		if copy is BaseMaterial3D:
			copy.use_z_clip_scale = true
		_set_depth_scale(copy, _scale)
		_copies[source] = copy
	return _copies[source]


func set_pullback(weight: float) -> void:
	var depth_scale := lerpf(1.0, 0.01, weight)
	if is_equal_approx(depth_scale, _scale):
		return
	_scale = depth_scale
	for copy: Material in _copies.values():
		_set_depth_scale(copy, depth_scale)


func _set_depth_scale(material: Material, scale: float) -> void:
	if material is BaseMaterial3D:
		material.z_clip_scale = scale
	elif material is ShaderMaterial:
		material.set_shader_parameter(DEPTH_PARAMETER, scale)


func restore() -> void:
	for part_id: int in _originals:
		var part := instance_from_id(part_id) as MeshInstance3D
		if part == null:
			continue
		var original: Array = _originals[part_id]
		part.material_override = original[0]
		for i in range(1, original.size()):
			part.set_surface_override_material(i - 1, original[i])
	_originals.clear()
	_copies.clear()
	_scale = 1.0
