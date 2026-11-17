extends Node3D

const DUFFEL_SCENE := preload("res://scenes/objects/jewelry_duffel.tscn")
const SPAWN_CLEARANCE := 0.065

@onready var _furniture: AuirelFurnitureLayout = $Furniture
@onready var _tally: Label = $HUD/JewelryCount
@onready var _bags: Node3D = $JewelryBags
@onready var _world_collision: StaticBody3D = $WorldCollision

var rings: int = 0
var necklaces: int = 0


func _ready() -> void:
	_furniture.jewelry_collection_requested.connect(_collect_jewelry)
	_update_tally()


func _collect_jewelry(pickup: AuirelJewelryPickup, actor: CharacterBody3D) -> void:
	if pickup.kind == &"ring":
		if not _spawn_duffel(pickup, actor):
			if actor.has_method("show_interaction_message"):
				actor.show_interaction_message("Освободи место на полу для сумки")
			return
		rings += pickup.quantity
	else:
		necklaces += pickup.quantity
	pickup.take()
	_update_tally()


func _spawn_duffel(pickup: AuirelJewelryPickup, actor: CharacterBody3D) -> bool:
	var toward_tray := pickup.global_position - actor.global_position
	toward_tray.y = 0.0
	if toward_tray.length_squared() <= 0.001:
		toward_tray = Vector3.FORWARD
	var bag_basis := Basis.looking_at(toward_tray)
	var bag := DUFFEL_SCENE.instantiate() as JewelryDuffel
	var origin := _find_duffel_position(actor, bag_basis, bag)
	if not origin.is_finite():
		bag.free()
		return false
	bag.ring_count = pickup.quantity
	bag.transform = _bags.global_transform.affine_inverse() * Transform3D(bag_basis, origin)
	_bags.add_child(bag, true)
	return true


func _find_duffel_position(actor: CharacterBody3D, bag_basis: Basis, bag: JewelryDuffel) -> Vector3:
	var space := get_world_3d().direct_space_state
	var feet := actor.global_position
	var ignored: Array[RID] = [actor.get_rid()]
	var ground := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1, ignored)
	var access := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.32, Vector3.ZERO, bag.collision_mask, ignored)
	var clearance := PhysicsShapeQueryParameters3D.new()
	var shape := (bag.get_node("Collision") as CollisionShape3D).shape
	var height_above_floor := SPAWN_CLEARANCE - shape.get_debug_mesh().get_aabb().position.y
	clearance.shape = shape
	clearance.collision_mask = bag.collision_mask
	clearance.margin = 0.02
	for distance: float in [0.86, 1.30]:
		for angle: float in [0.0, PI / 3.0, -PI / 3.0, 2.0 * PI / 3.0, -2.0 * PI / 3.0, PI]:
			var point := feet + (-bag_basis.z).rotated(Vector3.UP, angle) * distance
			access.to = point + Vector3.UP * 0.32
			if not space.intersect_ray(access).is_empty():
				continue
			ground.from = point + Vector3.UP * 0.12
			ground.to = point + Vector3.DOWN * 0.80
			var floor_hit := space.intersect_ray(ground)
			if floor_hit.get("collider") != _world_collision or (floor_hit.normal as Vector3).y < 0.7:
				continue
			var origin := (floor_hit.position as Vector3) + Vector3.UP * height_above_floor
			clearance.transform = Transform3D(bag_basis, origin)
			if space.intersect_shape(clearance, 1).is_empty():
				return origin
	return Vector3.INF


func _update_tally() -> void:
	_tally.text = "Кольца  %d     Ожерелья  %d" % [rings, necklaces]
