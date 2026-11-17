extends Node3D
## Cosmetic only: banknotes follow host progress; geometry never awards loot.

const NOTES: PackedScene = preload("res://assets/models/loot/money/banknote_stack.glb")
var _station: CashPackingStation
var _notes: Array[Node3D] = []
var _origins: Array[Vector3] = []
var _bag: Node3D
var _body: MeshInstance3D
var _zip_front: MeshInstance3D
var _zip_back: MeshInstance3D
var _fill: Array[Node3D] = []
var _sign: Label3D


func _ready() -> void:
	_station = get_parent() as CashPackingStation
	_bag = _station.get_node("Duffel") as Node3D
	var plinth := BoxMesh.new()
	plinth.size = Vector3(1.9, 0.8, 0.95)
	_mesh(plinth, Vector3(0, 0.4, 0), Color("263640"), self)
	var top := BoxMesh.new()
	top.size = Vector3(1.94, 0.035, 0.99)
	_mesh(top, Vector3(0, 0.8, 0), Color("52646c"), self)
	for layer: int in range(4):
		for row: int in range(3):
			for column: int in range(3):
				var note := NOTES.instantiate() as Node3D
				add_child(note)
				note.scale = Vector3(1.15, 3.5, 1.1)
				var origin := Vector3(-0.45 + (column - 1) * 0.215, 0.83 + (3 - layer) * 0.105, (row - 1) * 0.12)
				note.position = origin
				_notes.append(note)
				_origins.append(origin)
	_build_duffel()
	_sign = Label3D.new()
	_sign.position = Vector3(0, 0.48, 0.482)
	_sign.font_size = 34
	_sign.pixel_size = 0.0035
	_sign.modulate = Color("77ddc4")
	add_child(_sign)


func _build_duffel() -> void:
	var body := CapsuleMesh.new()
	body.radius = 0.19
	body.height = 0.76
	body.radial_segments = 16
	body.rings = 4
	_body = _mesh(body, Vector3.ZERO, Color("173b48"), _bag)
	_body.rotation.z = PI * 0.5
	var opening := BoxMesh.new()
	opening.size = Vector3(0.5, 0.025, 0.22)
	_mesh(opening, Vector3(0, 0.172, 0), Color("10171a"), _bag)
	var zipper := BoxMesh.new()
	zipper.size = Vector3(0.53, 0.012, 0.018)
	_zip_front = _mesh(zipper, Vector3(0, 0.192, 0.10), Color("d6c59b"), _bag)
	_zip_back = _mesh(zipper, Vector3(0, 0.192, -0.10), Color("d6c59b"), _bag)
	for side: float in [-1.0, 1.0]:
		var pocket := BoxMesh.new()
		pocket.size = Vector3(0.045, 0.20, 0.25)
		_mesh(pocket, Vector3(side * 0.365, -0.015, 0), Color("102b34"), _bag)
		for strap_x: float in [-0.20, 0.20]:
			var strap := BoxMesh.new()
			strap.size = Vector3(0.035, 0.24, 0.018)
			_mesh(strap, Vector3(strap_x, -0.005, side * 0.177), Color("a8bdac"), _bag)
		for segment: int in range(12):
			var a: float = PI * segment / 12.0
			var b: float = PI * (segment + 1) / 12.0
			var from := Vector3(cos(a) * 0.2, 0.11 + sin(a) * 0.22, side * 0.12)
			var to := Vector3(cos(b) * 0.2, 0.11 + sin(b) * 0.22, side * 0.12)
			var tube := CylinderMesh.new()
			tube.top_radius = 0.012
			tube.bottom_radius = 0.012
			tube.height = from.distance_to(to)
			tube.radial_segments = 6
			var handle := _mesh(tube, (from + to) * 0.5, Color("a8bdac"), _bag)
			handle.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
	for index: int in range(4):
		var note := NOTES.instantiate() as Node3D
		_bag.add_child(note)
		var row := floori(index / 2.0)
		note.position = Vector3((index % 2 - 0.5) * 0.19, 0.155, (row - 0.5) * 0.08)
		_fill.append(note)
	var tag := BoxMesh.new()
	tag.size = Vector3(0.15, 0.08, 0.01)
	_mesh(tag, Vector3(0, 0.015, 0.19), Color("e3ad46"), _bag)


func _mesh(mesh: Mesh, local_position: Vector3, color: Color, parent: Node3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	instance.material_override = material
	parent.add_child(instance)
	instance.position = local_position
	return instance


func _process(_delta: float) -> void:
	var batches: int = _station.packed_batches
	var progress: float = _station.stage_progress
	for index: int in range(_notes.size()):
		var batch := floori(index / 9.0)
		var note: Node3D = _notes[index]
		note.visible = batch >= batches and not _station.sealed
		note.position = _origins[index]
		if batch == batches and batches < 4:
			var transfer: float = clampf(progress * 9.0 - float(index % 9), 0.0, 1.0)
			var destination: Vector3 = to_local(_bag.to_global(Vector3(0, 0.15, 0)))
			note.position = _origins[index].lerp(destination, transfer) + Vector3.UP * sin(transfer * PI) * 0.14
			note.visible = transfer < 1.0
	for index: int in range(_fill.size()):
		_fill[index].visible = index < batches and not _station.sealed
	var closing: float = progress if batches == 4 else 0.0
	if _station.sealed:
		closing = 1.0
	_zip_front.position.z = lerpf(0.10, 0.0, closing)
	_zip_back.position.z = -_zip_front.position.z
	_body.scale.x = lerpf(0.75, 1.0, float(batches) / 4.0)
	_sign.text = "CASH / PACK & CARRY\n" + ("READY TO MOVE" if _station.sealed else "%d / 4 LOADS" % batches)
