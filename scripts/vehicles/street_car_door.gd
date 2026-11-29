class_name StreetCarDoor
extends Area3D

@export_enum("FL", "FR", "RL", "RR") var door_index := 0
@onready var car: StreetCar = get_parent()


func get_prompt(actor: CharacterBody3D = null) -> String:
	if not car.player_accessible or is_instance_valid(car.driver) or car.has_seated_crew() or not car.is_stopped():
		return ""
	if door_index == 0:
		return "E — Drive" if car.damage.health > 0.0 else "Engine disabled"
	var open := car.visuals.is_door_open(StreetCarVisuals.DOORS[door_index])
	if open and door_index >= 2 and actor != null:
		var action := car.cargo.prompt(actor.loot_carrier, door_index - 2)
		if not action.is_empty():
			return action
	return "E — Close door" if open else "E — Open door"


func interact(actor: CharacterBody3D) -> void:
	if get_prompt(actor).is_empty() or not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	var door: String = StreetCarVisuals.DOORS[door_index]
	if door_index == 0:
		var session := car.get_node("Session") as StreetCarSession
		session.enter(actor)
		return
	if door_index >= 2 and car.visuals.is_door_open(door) and car.cargo.transfer(actor.loot_carrier, door_index - 2):
		return
	car.toggle_door(door, not car.visuals.is_door_open(door))
