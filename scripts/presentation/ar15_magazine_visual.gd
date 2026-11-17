extends Node3D
## Replaces only the magazine mesh; the weapon retains its animated pivot.

var _rounds: Array[Node3D] = []


func _ready() -> void:
	var magazine := get_parent().find_child("Magazine", true, false) as MeshInstance3D
	if magazine == null:
		return
	magazine.mesh = null
	var shell := _material(Color(0.13, 0.15, 0.16), 0.55, 0.48)
	var rubber := _material(Color(0.055, 0.062, 0.068), 0.1, 0.8)
	var brass := _material(Color(0.68, 0.46, 0.16), 0.72, 0.33)
	var copper := _material(Color(0.67, 0.30, 0.15), 0.65, 0.36)
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var levels: Array[float] = [0.018, -0.025, -0.083]
	for band: int in 2:
		for side: int in 8:
			_quad(mesh, _point(side, levels[band], false), _point(side + 1, levels[band], false), _point(side + 1, levels[band + 1], false), _point(side, levels[band + 1], false))
	for side: int in 8:
		# Inward walls and the rim leave a real opening around the cartridges.
		_quad(mesh, _point(side + 1, 0.018, true), _point(side, 0.018, true), _point(side, -0.078, true), _point(side + 1, -0.078, true))
		_quad(mesh, _point(side, 0.018, true), _point(side + 1, 0.018, true), _point(side + 1, 0.018, false), _point(side, 0.018, false))
	mesh.generate_normals()
	_add(magazine, mesh.commit(), shell, Vector3.ZERO)
	_box(magazine, Vector3(0.063, 0.009, 0.078), Vector3(0, -0.087, 0.012), rubber)
	for side: int in [-1, 1]:
		_box(magazine, Vector3(0.006, 0.014, 0.065), Vector3(side * 0.024, 0.020, -0.006), shell)
		for rib: int in 3:
			_box(magazine, Vector3(0.0025, 0.065, 0.004), Vector3(side * 0.030, -0.040, -0.028 + rib * 0.021), rubber)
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


func _point(index: int, height: float, inner: bool) -> Vector3:
	var corners: Array[Vector2] = [Vector2(-1, -0.8), Vector2(-0.8, -1), Vector2(0.8, -1), Vector2(1, -0.8), Vector2(1, 0.8), Vector2(0.8, 1), Vector2(-0.8, 1), Vector2(-1, 0.8)]
	var size := Vector2(0.027 if inner else 0.030, 0.033 if inner else 0.036)
	var p := corners[index % 8] * size
	return Vector3(p.x, height, p.y - 0.007 + pow(maxf(-height, 0.0) / 0.083, 2) * 0.017)


func _quad(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for vertex: Vector3 in [a, b, c, a, c, d]:
		mesh.add_vertex(vertex)


func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(parent, mesh, material, at)


func _add(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part
