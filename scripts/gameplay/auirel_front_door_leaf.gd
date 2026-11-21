class_name AuirelFrontDoorLeaf
extends "res://scripts/gameplay/auirel_rear_door_leaf.gd"

var glass_broken: bool = false

@onready var _glazing: MeshInstance3D = $Glazing
@onready var _glass_collision: CollisionShape3D = $GlassCollision


func _ready() -> void:
	add_to_group("blast_glass")


func get_glass_collision() -> CollisionShape3D:
	return _glass_collision


func break_from_hit(shape_index: int) -> bool:
	if shape_index < 0 or shape_owner_get_owner(shape_find_owner(shape_index)) != _glass_collision:
		return false
	return break_glass()


func break_glass(blast_origin: Vector3 = Vector3.INF) -> bool:
	if glass_broken or not multiplayer.is_server() or not is_multiplayer_authority():
		return false
	glass_broken = true
	_glazing.hide()
	_glass_collision.set_deferred("disabled", true)
	AuirelGlassShards.burst(self, _glass_collision, 48, blast_origin)
	return true
