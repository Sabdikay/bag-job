extends Area3D

@export_enum("FL", "FR", "RL", "RR") var door_index := 0
@onready var car: StreetCar = get_parent()


func get_prompt() -> String:
	if not car.player_accessible or is_instance_valid(car.driver) or not car.is_stopped():
		return ""
	if door_index == 0:
		return "E — Drive sedan"
	return "E — Close door" if car.visuals.is_door_open(StreetCarVisuals.DOORS[door_index]) else "E — Open door"


func interact(actor: CharacterBody3D) -> void:
	if get_prompt().is_empty() or not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	var door: String = StreetCarVisuals.DOORS[door_index]
	if door_index == 0:
		var session := car.get_node("Session") as StreetCarSession
		session.enter(actor)
		return
	car.toggle_door(door, not car.visuals.is_door_open(door))
