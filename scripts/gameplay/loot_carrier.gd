class_name LootCarrier
extends Node3D
## One physical carry slot; this node is the camera-relative hold target.

@onready var _view: Camera3D = get_parent() as Camera3D
@onready var _actor: CharacterBody3D = _view.get_parent() as CharacterBody3D

var _carried: CarryableLoot

var held_loot: CarryableLoot:
	get:
		if is_instance_valid(_carried) and _carried.is_held_by(_actor):
			return _carried
		return null


func try_interact(target: Node3D) -> bool:
	if not multiplayer.is_server():
		return false
	if held_loot != null:
		return drop()
	var loot: CarryableLoot = target as CarryableLoot
	if loot == null or not loot.try_pick_up(_actor, _view, self):
		return false
	_carried = loot
	return true


func drop(throw_item: bool = false) -> bool:
	var loot: CarryableLoot = held_loot
	if loot == null:
		return false
	var direction: Vector3 = -_view.global_basis.z if throw_item else Vector3.ZERO
	if not loot.release(_actor, direction):
		return false
	_carried = null
	return true


func get_prompt(target: Node3D) -> String:
	if held_loot != null:
		return "E — Drop %s   /   LMB — Throw" % held_loot.display_name
	var loot: CarryableLoot = target as CarryableLoot
	if loot != null and loot.can_pick_up(_actor, _view):
		return "E — Pick up %s" % loot.display_name
	return ""


func _exit_tree() -> void:
	if is_instance_valid(_carried) and is_instance_valid(_actor):
		_carried.release(_actor)
