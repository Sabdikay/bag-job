class_name LootCarrier
extends Node3D
## Carries hand-held loot at this node and mounts the jewelry duffel on the back.

signal carry_state_changed(is_carrying: bool)
signal loot_thrown()

const DUFFEL_THROW_TIME := 0.65

@onready var _view: Camera3D = get_parent() as Camera3D
@onready var _actor: CharacterBody3D = _view.get_parent() as CharacterBody3D

var _carried: CarryableLoot
var _duffel: JewelryDuffel
var _carry_active: bool = false
var _throw_key_held := false
var _charging_duffel := false
var duffel_throw_progress := 0.0

var held_loot: CarryableLoot:
	get:
		if is_instance_valid(_carried) and _carried.is_held_by(_actor):
			return _carried
		return null

var worn_duffel: JewelryDuffel:
	get:
		if is_instance_valid(_duffel) and _duffel.is_held_by(_actor):
			return _duffel
		return null


func has_load() -> bool:
	return held_loot != null or worn_duffel != null


func _physics_process(_delta: float) -> void:
	if _carry_active and held_loot == null:
		_clear_carry()


func try_interact(target: Node3D) -> bool:
	if not multiplayer.is_server():
		return false
	if held_loot != null:
		return drop()
	var loot: CarryableLoot = target as CarryableLoot
	if worn_duffel != null and not loot is PhysicalFurniture:
		return false
	if loot == null or not loot.try_pick_up(_actor, _view, self):
		return false
	if loot is JewelryDuffel:
		_duffel = loot
		return true
	cancel_duffel_throw()
	_carried = loot
	_carry_active = true
	carry_state_changed.emit(true)
	return true


func drop(throw_item: bool = false) -> bool:
	var loot: CarryableLoot = held_loot
	if loot == null or (throw_item and not loot.throwable):
		return false
	var direction: Vector3 = -_view.global_basis.z if throw_item else Vector3.ZERO
	if not loot.release(_actor, direction):
		return false
	if throw_item:
		loot_thrown.emit()
	_clear_carry()
	return true


func release_worn_duffel() -> void:
	var bag := worn_duffel
	if bag != null and bag.is_inside_tree() and not bag.release(_actor):
		bag.reset_to_spawn()
	_duffel = null
	cancel_duffel_throw()


func stow_worn_duffel(mount: Node3D) -> JewelryDuffel:
	var bag := worn_duffel
	if bag == null or not bag.stow_in(_actor, mount):
		return null
	_duffel = null
	cancel_duffel_throw()
	return bag


func take_stowed_duffel(bag: JewelryDuffel, mount: Node3D) -> bool:
	if has_load() or not bag.take_from_cargo(_actor, mount):
		return false
	_duffel = bag
	return true


func update_duffel_throw(delta: float, pressed: bool, can_charge: bool) -> void:
	var started := pressed and not _throw_key_held
	_throw_key_held = pressed
	var bag := worn_duffel
	if not pressed or not can_charge or not multiplayer.is_server() or bag == null or held_loot != null:
		cancel_duffel_throw()
		return
	if started:
		_charging_duffel = true
	if not _charging_duffel:
		return
	duffel_throw_progress = minf(duffel_throw_progress + delta / DUFFEL_THROW_TIME, 1.0)
	if duffel_throw_progress >= 1.0:
		if bag.release(_actor, -_view.global_basis.z):
			_duffel = null
			loot_thrown.emit()
		elif _actor.has_method("show_interaction_message"):
			_actor.show_interaction_message("Освободи место для сумки")
		cancel_duffel_throw()


func cancel_duffel_throw() -> void:
	_charging_duffel = false
	duffel_throw_progress = 0.0


func _clear_carry() -> void:
	_carried = null
	_carry_active = false
	carry_state_changed.emit(false)


func get_prompt(target: Node3D, furniture: PhysicalFurniture = null) -> String:
	if furniture != null:
		if furniture.can_throw_held():
			return "E — Place %s   /   LMB — Throw" % furniture.display_name
		return "E — Release %s" % furniture.display_name
	if held_loot != null:
		if not held_loot.throwable:
			return "E — Place %s" % held_loot.display_name
		return "E — Drop %s   /   LMB — Throw" % held_loot.display_name
	var loot: CarryableLoot = target as CarryableLoot
	if loot is PhysicalFurniture:
		var prop := loot as PhysicalFurniture
		if prop.active_grip < 0 and prop.grip_for(_actor) >= 0:
			match prop.get_mode_for(_actor):
				PhysicalFurniture.Mode.LIFT:
					return "E — Lift %s" % prop.display_name
				PhysicalFurniture.Mode.DRAG:
					return "E — Grab %s" % prop.display_name
		return ""
	var bag := worn_duffel
	if bag != null:
		if target != null and target.has_method("interact"):
			return ""
		return "Hold G — Throw %s" % bag.display_name
	if loot != null and loot.can_pick_up(_actor, _view):
		return "E — Pick up %s" % loot.display_name
	return ""


func _exit_tree() -> void:
	if is_instance_valid(_actor):
		if held_loot != null:
			held_loot.release(_actor)
		release_worn_duffel()
