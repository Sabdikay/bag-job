extends Node3D
## Both AR-15 magazine models share the same animated cartridge stack.

var _rounds: Array[Node3D] = []


func _ready() -> void:
	var magazine: Node3D = $"../Model/MagazinePivot"
	var brass := _material(Color(0.68, 0.46, 0.16), 0.72, 0.33)
	var copper := _material(Color(0.67, 0.30, 0.15), 0.65, 0.36)
	for index: int in 6:
		var round_node := Node3D.new()
		round_node.name = "Cartridge%d" % index
		round_node.position = Vector3(-0.009 if index % 2 == 0 else 0.009, 0.028 - index * 0.006, 0)
		magazine.add_child(round_node)
		_rounds.append(round_node)
		var casing := CylinderMesh.new()
		casing.top_radius = 0.0053
		casing.bottom_radius = 0.0058
		casing.height = 0.042
		casing.radial_segments = 12
		var case_mesh := _add(round_node, casing, brass, Vector3(0, 0, -0.004))
		case_mesh.rotation.x = -PI / 2
		var tip := CylinderMesh.new()
		tip.top_radius = 0.001
		tip.bottom_radius = 0.0053
		tip.height = 0.018
		tip.radial_segments = 12
		var tip_mesh := _add(round_node, tip, copper, Vector3(0, 0, -0.034))
		tip_mesh.rotation.x = -PI / 2


func set_round_count(count: int) -> void:
	for index: int in _rounds.size():
		_rounds[index].visible = index < count


func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _add(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part
