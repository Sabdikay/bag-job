class_name GrenadeModel
extends RefCounted
## Original stylized props shared by the rack, the held item and the projectile.

enum Kind { FRAG, SMOKE, FLASH }
const LABELS: Array[String] = ["Frag", "Smoke", "Flash"]
const COLORS: Array[Color] = [Color("#59653d"), Color("#6f8f92"), Color("#c5a85e")]


static func create(kind: int) -> Node3D:
	var model := Node3D.new()
	var body: PrimitiveMesh
	if kind == Kind.FRAG:
		var shell := SphereMesh.new()
		shell.radius = 0.057
		shell.height = 0.128
		shell.radial_segments = 12
		shell.rings = 6
		body = shell
	else:
		body = _cylinder(0.044, 0.148)
	_part(model, body, COLORS[kind], Vector3.ZERO)
	if kind == Kind.FRAG:
		for height: float in [-0.023, 0.012]:
			_part(model, _cylinder(0.056, 0.009), Color("#3b432d"), Vector3.UP * height)
	else:
		_part(model, _cylinder(0.045, 0.024), Color("#ebe2b9") if kind == Kind.SMOKE else Color("#343839"), Vector3.UP * 0.028)
	_part(model, _cylinder(0.029, 0.024), Color("#333a3b"), Vector3.UP * 0.078)
	var lever := BoxMesh.new()
	lever.size = Vector3(0.018, 0.086, 0.026)
	_part(model, lever, Color("#737471"), Vector3(0.043, 0.057, 0.0)).rotation.z = -0.23
	var ring := TorusMesh.new()
	ring.inner_radius = 0.009
	ring.outer_radius = 0.015
	ring.rings = 10
	ring.ring_segments = 6
	_part(model, ring, Color("#d2cebe"), Vector3(-0.026, 0.088, 0.0)).rotation.x = PI * 0.5
	return model


static func _cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	return mesh


static func _part(parent: Node3D, mesh: PrimitiveMesh, color: Color, point: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.68
	paint.metallic = 0.18
	mesh.material = paint
	instance.mesh = mesh
	instance.position = point
	parent.add_child(instance)
	return instance
