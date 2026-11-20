class_name BulletWound
extends Node3D
## Bounded surface stain and short droplets; neck wounds pulse until stopped.

var droplets: CPUParticles3D
var show_stain: bool = true


func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.23, 0.012, 0.018)
	material.roughness = 0.45
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if show_stain:
		_add_stain(material)
	_add_droplets(material)


func _add_stain(material: StandardMaterial3D) -> void:
	var stain := SurfaceTool.new()
	stain.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in 14:
		var angle := TAU * index / 14.0
		var next := TAU * (index + 1) / 14.0
		stain.add_vertex(Vector3.ZERO)
		stain.add_vertex(Vector3(cos(angle), sin(angle), 0) * (0.023 if index % 3 else 0.017))
		stain.add_vertex(Vector3(cos(next), sin(next), 0) * (0.023 if (index + 1) % 3 else 0.017))
	stain.generate_normals()
	var mark := MeshInstance3D.new()
	mark.mesh = stain.commit()
	mark.material_override = material
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)


func _add_droplets(material: StandardMaterial3D) -> void:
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
	var drop := SphereMesh.new()
	drop.radius = 0.003
	drop.height = 0.009
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = material
	droplets.mesh = drop
	add_child(droplets)


func start(neck: bool) -> void:
	droplets.one_shot = not neck
	droplets.explosiveness = 0.8 if neck else 1.0
	droplets.emitting = true


func stop_bleeding() -> void:
	droplets.emitting = false
