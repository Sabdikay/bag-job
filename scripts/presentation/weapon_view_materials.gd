class_name WeaponViewMaterials
extends RefCounted
## Private material instances keep camera depth adjustments off world models.

var _copies: Dictionary[BaseMaterial3D, BaseMaterial3D] = {}
var _originals: Dictionary[MeshInstance3D, Array] = {}
var _scale := 1.0


func bind(part: MeshInstance3D) -> void:
	if part.mesh == null or _originals.has(part):
		return
	var original: Array[Material] = [part.material_override]
	if part.material_override is BaseMaterial3D:
		part.material_override = _view_material(part.material_override)
	elif part.material_override == null:
		for i in part.mesh.get_surface_count():
			original.append(part.get_surface_override_material(i))
			var material := part.get_active_material(i) as BaseMaterial3D
			if material != null:
				part.set_surface_override_material(i, _view_material(material))
	_originals[part] = original


func _view_material(source: BaseMaterial3D) -> BaseMaterial3D:
	if not _copies.has(source):
		var copy := source.duplicate() as BaseMaterial3D
		copy.use_z_clip_scale = true
		copy.z_clip_scale = _scale
		_copies[source] = copy
	return _copies[source]


func set_pullback(weight: float) -> void:
	var depth_scale := lerpf(1.0, 0.01, weight)
	if is_equal_approx(depth_scale, _scale):
		return
	_scale = depth_scale
	for copy: BaseMaterial3D in _copies.values():
		copy.z_clip_scale = depth_scale


func restore() -> void:
	for part: MeshInstance3D in _originals:
		if is_instance_valid(part):
			var original: Array = _originals[part]
			part.material_override = original[0]
			for i in range(1, original.size()):
				part.set_surface_override_material(i - 1, original[i])
	_originals.clear()
	_copies.clear()
	_scale = 1.0
