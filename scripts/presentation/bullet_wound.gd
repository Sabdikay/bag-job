class_name BulletWound
extends Node3D
## Bounded surface stain and short droplets; neck wounds pulse until stopped.

var droplets: CPUParticles3D
var show_stain: bool = true

static var _shared_material: StandardMaterial3D
static var _shared_stain_mesh: ArrayMesh
static var _shared_drop_mesh: SphereMesh


static func _ensure_resources() -> void:
	if _shared_material == null:
		_shared_material = StandardMaterial3D.new()
		_shared_material.albedo_color = Color(0.23, 0.012, 0.018)
		_shared_material.roughness = 0.45
		_shared_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _shared_stain_mesh == null:
		var stain := SurfaceTool.new()
		stain.begin(Mesh.PRIMITIVE_TRIANGLES)
		for index: int in 14:
			var angle := TAU * index / 14.0
			var next := TAU * (index + 1) / 14.0
			stain.add_vertex(Vector3.ZERO)
			stain.add_vertex(Vector3(cos(angle), sin(angle), 0) * (0.023 if index % 3 else 0.017))
			stain.add_vertex(Vector3(cos(next), sin(next), 0) * (0.023 if (index + 1) % 3 else 0.017))
		stain.generate_normals()
		_shared_stain_mesh = stain.commit()
	if _shared_drop_mesh == null:
		_shared_drop_mesh = SphereMesh.new()
		_shared_drop_mesh.radius = 0.003
		_shared_drop_mesh.height = 0.009
		_shared_drop_mesh.radial_segments = 6
		_shared_drop_mesh.rings = 3
		_shared_drop_mesh.material = _shared_material


static func clear_shared_resources() -> void:
	_shared_material = null
	_shared_stain_mesh = null
	_shared_drop_mesh = null


func _ready() -> void:
	_ensure_resources()
	if show_stain:
		_add_stain(_shared_material)
	_add_droplets(_shared_material)


func _add_stain(material: StandardMaterial3D) -> void:
	var mark := MeshInstance3D.new()
	mark.mesh = _shared_stain_mesh
	mark.material_override = material
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)


func _add_droplets(_material: StandardMaterial3D) -> void:
	droplets = CPUParticles3D.new()
	droplets.amount = 16
	droplets.lifetime = 0.45
	droplets.one_shot = true
	droplets.emitting = false
	droplets.explosiveness = 1.0
	droplets.direction = Vector3.FORWARD
	droplets.spread = 24.0
	droplets.initial_velocity_min = 0.35
	droplets.initial_velocity_max = 0.85
	droplets.gravity = Vector3(0, -3.5, 0)
	droplets.local_coords = false
	droplets.scale_amount_min = 0.45
	droplets.scale_amount_max = 1.0
	droplets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	droplets.mesh = _shared_drop_mesh
	add_child(droplets)


func start(neck: bool) -> void:
	droplets.one_shot = not neck
	droplets.explosiveness = 0.8 if neck else 1.0
	droplets.emitting = true


func stop_bleeding() -> void:
	droplets.emitting = false
