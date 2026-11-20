extends Node3D
## Three independently targeted offers, with repeatable practice stock.

@export var price: int = 0
@export var vendor: Node3D


func _ready() -> void:
	if price > 0:
		_add_counter()
	for kind: int in GrenadeModel.LABELS.size():
		var offer := preload("res://scripts/gameplay/grenade_offer.gd").new() as Area3D
		offer.kind = kind
		offer.price = price
		offer.vendor = vendor
		offer.position = Vector3((kind - 1) * 0.39, 0.12, 0)
		add_child(offer)


func _add_counter() -> void:
	var counter := StaticBody3D.new()
	counter.position.y = -0.41
	add_child(counter)
	var dimensions := Vector3(1.32, 0.82, 0.50)
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#363932")
	paint.roughness = 0.8
	mesh.material = paint
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	counter.add_child(surface)
	var shape := BoxShape3D.new()
	shape.size = dimensions
	var collider := CollisionShape3D.new()
	collider.shape = shape
	counter.add_child(collider)
