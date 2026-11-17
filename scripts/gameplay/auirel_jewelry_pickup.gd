class_name AuirelJewelryPickup
extends Area3D

signal collection_requested(pickup: AuirelJewelryPickup, actor: CharacterBody3D)

var kind: StringName
var quantity: int
var visual: Node3D
var taken: bool = false


func configure(item_kind: StringName, model: Node3D, bounds: AABB, item_quantity: int) -> void:
	kind = item_kind
	quantity = item_quantity
	visual = model
	position = bounds.get_center()
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = false
	var box := BoxShape3D.new()
	box.size = bounds.size.max(Vector3(0.12, 0.1, 0.1))
	var collider := CollisionShape3D.new()
	collider.shape = box
	add_child(collider)


func interact(actor: CharacterBody3D) -> bool:
	if taken or not multiplayer.is_server() or not is_multiplayer_authority():
		return false
	if not is_instance_valid(actor) or not actor.is_inside_tree():
		return false
	if actor.global_position.distance_to(global_position) > 3.2:
		return false
	collection_requested.emit(self, actor)
	return taken


func take() -> void:
	taken = true
	collision_layer = 0
	visual.hide()


func get_prompt() -> String:
	if kind == &"necklace":
		return "E — Take necklace"
	return "E — Bag rings ×%d" % quantity
