class_name PistolPickup
extends Node3D

@onready var weapon: PistolWeapon = $Weapon
@onready var _stand_transform: Transform3D = weapon.transform
@onready var _home_transform := transform

var _holder: CharacterBody3D
var _dropped_state: PistolWeapon.TravelState
var display_modules := 0:
	set(value):
		display_modules = value
		if is_instance_valid(weapon) and weapon.get_parent() == self:
			weapon.set_modules(value)
var taken: bool = false:
	set(value):
		taken = value
		if is_instance_valid(weapon) and weapon.get_parent() == self:
			weapon.visible = not taken


func _ready() -> void:
	if weapon is VectorWeapon:
		(weapon as VectorWeapon).pickup = self


func get_prompt() -> String:
	return "%s taken" % weapon.display_name if taken else "E — Pick up %s" % (
		weapon.display_name if weapon.kind != PistolWeapon.Kind.M1911 else weapon.display_name.to_lower()
	)


func interact(actor: CharacterBody3D, animate_switch: bool = true) -> bool:
	if not multiplayer.is_server() or taken or not is_instance_valid(weapon) or weapon.is_active():
		return false
	if not is_instance_valid(actor) or not actor.has_method("equip_pistol"):
		return false
	if not actor.call("equip_pistol", weapon, animate_switch):
		return false
	_holder = actor
	taken = true
	if _dropped_state != null:
		weapon.restore_travel_state(_dropped_state)
		_dropped_state = null
	return true


func drop_to(actor: CharacterBody3D, pose: Transform3D) -> bool:
	if not multiplayer.is_server() or actor != _holder or not weapon.is_active():
		return false
	_dropped_state = weapon.capture_travel_state()
	actor.call("unequip_pistol", weapon)
	weapon.reparent(self, false)
	weapon.transform = _stand_transform
	display_modules = weapon.get_module_mask()
	global_transform = pose
	_holder = null
	taken = false
	return true


func return_from(actor: Node) -> void:
	if actor != null and actor == _holder:
		reset_pickup()


func reset_pickup() -> void:
	if is_instance_valid(_holder) and is_instance_valid(weapon):
		_holder.call("unequip_pistol", weapon)
		weapon.deactivate()
		if weapon.get_parent() != self:
			weapon.reparent(self, false)
		weapon.transform = _stand_transform
		if weapon is HK416Weapon:
			weapon.set_modules(weapon.model.default_modules)
		elif weapon.get_module_mask() != 0:
			weapon.set_modules(0)
	if weapon is VectorWeapon:
		display_modules = 0
	_holder = null
	_dropped_state = null
	transform = _home_transform
	taken = false
