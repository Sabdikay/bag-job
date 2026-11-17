class_name AuirelFrontDoorLeaf
extends "res://scripts/gameplay/auirel_rear_door_leaf.gd"

var glass_broken: bool = false

@onready var _glazing: MeshInstance3D = $Glazing
@onready var _glass_collision: CollisionShape3D = $GlassCollision


func break_from_hit(shape_index: int) -> bool:
	if glass_broken or shape_index < 0 or not multiplayer.is_server() or not is_multiplayer_authority():
		return false
	if shape_owner_get_owner(shape_find_owner(shape_index)) != _glass_collision:
		return false
	glass_broken = true
	_glazing.hide()
	_glass_collision.set_deferred("disabled", true)
	AuirelGlassShards.burst(self, _glass_collision, 48)
	return true
