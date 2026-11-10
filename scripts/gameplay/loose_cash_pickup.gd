class_name LooseCashPickup
extends Area3D
## Small cash goes into a pocket, not the two-handed physical carry slot.

@export var display_name: String = "Cash"
@export_range(1, 10000) var cash_amount: int = 100

var collector_peer_id: int = 0:
	set(value):
		collector_peer_id = value
		visible = value == 0
		collision_layer = 4 if value == 0 else 0


func get_prompt() -> String:
	return "" if collector_peer_id != 0 else "E — Pocket cash  /  $%d" % cash_amount


func interact(actor: CharacterBody3D) -> bool:
	if not multiplayer.is_server() or not is_multiplayer_authority() or collector_peer_id != 0:
		return false
	if not is_instance_valid(actor) or actor._is_dead or actor._safe_carrying:
		return false
	if actor.loot_carrier == null or actor.loot_carrier.held_loot != null:
		return false
	if actor.camera.global_position.distance_to(global_position) > 2.5 or not actor._is_valid_interaction_target(self):
		return false
	collector_peer_id = actor.owner_peer_id
	actor.pocket_cash += cash_amount
	return true


func return_from(peer_id: int) -> void:
	if multiplayer.is_server() and collector_peer_id == peer_id:
		collector_peer_id = 0
