@tool
extends Node3D
## Render a decorative jewelry model using the supplied gem optics. The editable
## GLB stays untouched; like stones share a MultiMesh and a shader material.
@export var model: PackedScene

const CUTS := preload("res://assets/models/jewelry/gem_optics/gem_cuts.gd")
const GEM_SHADER := preload("res://assets/models/jewelry/gem_optics/gem.gdshader")
const STUDIO := preload("res://assets/models/jewelry/gem_optics/studio.hdr")
static var _materials: Dictionary[String, ShaderMaterial] = {}

func _ready() -> void:
	if model == null or has_node("Model"):
		return
	var source := model.instantiate() as Node3D
	source.name = "Model"
	add_child(source, false, Node.INTERNAL_MODE_BACK)
	var groups: Dictionary[String, Array] = {}
	for part: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var bits := String(part.name).split("_")
		if bits.size() != 3 or not CUTS.PLANES.has(bits[0]) or not CUTS.COLOURS.has(bits[1]):
			continue
		var key := bits[0] + "_" + bits[1]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(part)
	for key: String in groups:
		var stones: Array = groups[key]
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = stones[0].mesh
		instances.instance_count = stones.size()
		for i in stones.size():
			var stone: MeshInstance3D = stones[i]
			instances.set_instance_transform(i, _relative_transform(stone, source))
		var group := MultiMeshInstance3D.new()
		group.name = "Gems_" + key
		group.multimesh = instances
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.material_override = _material(key)
		source.add_child(group)
		for stone: MeshInstance3D in stones:
			stone.free()

static func _relative_transform(stone: Node3D, source: Node3D) -> Transform3D:
	var result := stone.transform
	var parent := stone.get_parent_node_3d()
	while parent != null and parent != source:
		result = parent.transform * result
		parent = parent.get_parent_node_3d()
	return result

static func _material(key: String) -> ShaderMaterial:
	if not _materials.has(key):
		var cut := key.get_slice("_", 0)
		var colour := key.get_slice("_", 1)
		var mat := ShaderMaterial.new()
		mat.shader = GEM_SHADER
		var planes := PackedVector4Array(CUTS.PLANES[cut])
		var count := planes.size()
		planes.resize(112)
		mat.set_shader_parameter("planes", planes)
		mat.set_shader_parameter("plane_count", count)
		mat.set_shader_parameter("studio", STUDIO)
		for parameter: String in CUTS.COLOURS[colour]:
			mat.set_shader_parameter(parameter, CUTS.COLOURS[colour][parameter])
		mat.set_shader_parameter("brightness", CUTS.LIGHT.get(colour, 1.0))
		_materials[key] = mat
	return _materials[key]
