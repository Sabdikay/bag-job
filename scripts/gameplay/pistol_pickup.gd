class_name PistolPickup
extends Node3D

@onready var weapon: PistolWeapon = $Weapon
@onready var _stand_transform: Transform3D = weapon.transform

var _holder: CharacterBody3D
var taken: bool = false:
	set(value):
		taken = value
		if is_instance_valid(weapon) and weapon.get_parent() == self:
			weapon.visible = not taken


func get_prompt() -> String:
	return "%s taken" % weapon.display_name if taken else "E — Pick up %s" % (
		weapon.display_name if weapon.kind == PistolWeapon.Kind.AR15 else weapon.display_name.to_lower()
	)


func interact(actor: CharacterBody3D) -> bool:
	if not multiplayer.is_server() or taken or not is_instance_valid(weapon) or weapon.is_active():
		return false
	if not is_instance_valid(actor) or not actor.has_method("equip_pistol"):
		return false
	actor.call("equip_pistol", weapon)
	if not weapon.is_active():
		return false
	_holder = actor
	taken = true
	return true


func return_from(actor: Node) -> void:
	if actor != null and actor == _holder:
		reset_pickup()


func reset_pickup() -> void:
	if is_instance_valid(_holder) and is_instance_valid(weapon):
		_holder.call("unequip_pistol", weapon)
		weapon.deactivate()
		weapon.reparent(self, false)
		weapon.transform = _stand_transform
	_holder = null
	taken = false
