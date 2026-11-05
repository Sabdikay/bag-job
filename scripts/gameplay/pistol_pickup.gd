class_name PistolPickup
extends StaticBody3D

@onready var weapon: PistolWeapon = $Weapon


func get_prompt() -> String:
	return "E — Pick up pistol"


func interact(actor: CharacterBody3D) -> bool:
	if not is_instance_valid(actor) or not actor.has_method("equip_pistol"):
		return false
	if weapon.is_active():
		return false
	actor.call("equip_pistol", weapon)
	return true
