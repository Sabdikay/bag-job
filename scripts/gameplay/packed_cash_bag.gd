extends CarryableLoot
## Present from scene load so packing cannot duplicate or network-spawn bags.

var _unlocked: bool = false


func _physics_process(delta: float) -> void:
	var station := get_parent() as CashPackingStation
	if not station.sealed:
		if _unlocked and multiplayer.is_server():
			_stop_carry()
		_unlocked = false
		freeze = true
		collision_layer = 0
		return
	if not _unlocked:
		_unlocked = true
		freeze = not multiplayer.is_server()
		_frozen_for_replication = not multiplayer.is_server()
		collision_layer = PHYSICS_LAYER
	super._physics_process(delta)


func can_pick_up(actor: CharacterBody3D, view: Camera3D) -> bool:
	return (get_parent() as CashPackingStation).sealed and super.can_pick_up(actor, view)


func reset_to_spawn() -> void:
	if not multiplayer.is_server():
		return
	if is_instance_valid(_holder):
		var carrier := _holder.get_node_or_null("Camera3D/LootCarrier") as LootCarrier
		if carrier != null:
			carrier.drop()
	super.reset_to_spawn()
