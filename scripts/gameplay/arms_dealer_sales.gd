class_name ArmsDealerSales
extends StaticBody3D
## Shop transactions use the dealer's existing interaction collider.

enum Item { FRAG, SMOKE, FLASH, PISTOL, RIFLE }

const OFFERS: Array[Dictionary] = [
	{"id": Item.FRAG, "name": "Frag grenade", "price": 50},
	{"id": Item.SMOKE, "name": "Smoke grenade", "price": 50},
	{"id": Item.FLASH, "name": "Flash grenade", "price": 50},
	{"id": Item.PISTOL, "name": "Pistol", "price": 500},
	{"id": Item.RIFLE, "name": "AR-15", "price": 1000},
]
const HANDOFF_REACH := 3.5

@onready var _dealer := get_parent() as ArmsDealerAnimation

var _browsing: bool = false
var _pending_item: int = -1
var _buyer: CharacterBody3D
var _handoff_started: bool = false
var shop_feedback: String = ""


func _ready() -> void:
	set_physics_process(false)


func get_prompt() -> String:
	return "E — Browse Arms Dealer" if _dealer_available() else "Arms Dealer unavailable"


func interact(actor: CharacterBody3D) -> bool:
	return actor.open_dealer_shop(self)


func shop_name() -> String:
	return "Arms Dealer"


func shop_offers() -> Array[Dictionary]:
	return OFFERS


func preview_shop_item(item: int) -> void:
	_browsing = true
	shop_feedback = ""
	if item >= Item.PISTOL:
		_dealer.browse_case()
	else:
		_dealer.browse_grenade(item)


func close_shop_preview() -> void:
	_browsing = false
	if not shop_purchase_pending():
		_dealer.close_shop_preview()


func shop_focus(item: int) -> Vector3:
	if item >= Item.PISTOL:
		var case_point := global_position + global_basis.z * 0.68 + Vector3.UP * 0.20
		return _dealer.firearm_handoff_focus(case_point)
	return global_position + Vector3.UP * 1.15


func owns_shop_item(actor: CharacterBody3D, item: int) -> bool:
	return item >= Item.PISTOL and actor.owns_weapon(_weapon_kind(item))


func shop_purchase_pending() -> bool:
	return _pending_item >= 0


func can_shop(actor: CharacterBody3D) -> bool:
	if not multiplayer.is_server() or not is_instance_valid(actor) or actor._is_dead or not _dealer_available():
		return false
	if actor.get_world_3d() != get_world_3d() or actor.global_position.distance_squared_to(global_position) > HANDOFF_REACH * HANDOFF_REACH:
		return false
	var eye: Vector3 = actor.camera.global_position
	var chest := global_position + Vector3.UP * 1.2
	if GrenadeBurst.blocks_sight(self, chest, eye):
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, chest, 1 | CarryableLoot.PHYSICS_LAYER, [actor.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == self


func buy_shop_item(actor: CharacterBody3D, item: int) -> String:
	if item < 0 or item >= OFFERS.size() or not _browsing or shop_purchase_pending() or not can_shop(actor):
		return "Dealer unavailable"
	var offer := OFFERS[item]
	if owns_shop_item(actor, item):
		return "Already owned"
	if actor.pocket_cash < int(offer.price):
		return "Need $%d in pocket cash" % offer.price
	preview_shop_item(item)
	_buyer = actor
	_pending_item = item
	shop_feedback = "Preparing %s…" % offer.name
	set_physics_process(true)
	return shop_feedback


func _physics_process(_delta: float) -> void:
	if not can_shop(_buyer):
		if _pending_item >= Item.PISTOL:
			_dealer.cancel_firearm_handoff()
		else:
			_dealer.cancel_grenade_handoff()
		_finish_sale("Sale cancelled")
		return
	var offer := OFFERS[_pending_item]
	if _pending_item >= Item.PISTOL:
		_advance_firearm_sale(offer)
		return
	if _handoff_started:
		var time := _dealer.grenade_handoff_time()
		if time < 0.0:
			_finish_sale("Sale cancelled")
		elif time >= ArmsDealerAnimation.GRENADE_RELEASE_TIME:
			var delivered: bool = _buyer.add_grenade(_pending_item, int(offer.price))
			_finish_sale("%s added to slot 3" % offer.name if delivered else "Sale unavailable")
	elif _dealer.grenade_preview_complete(_pending_item):
		_handoff_started = _dealer.begin_grenade_handoff(_pending_item)
		if _handoff_started:
			shop_feedback = "Handing over %s…" % offer.name
		else:
			_finish_sale("Sale unavailable")


func _advance_firearm_sale(offer: Dictionary) -> void:
	var kind := _weapon_kind(_pending_item)
	if not _handoff_started:
		if _dealer.case_is_open():
			_handoff_started = _dealer.begin_firearm_handoff(kind)
			if _handoff_started:
				shop_feedback = "Handing over %s…" % offer.name
			else:
				_finish_sale("Sale unavailable")
		return
	var time := _dealer.firearm_handoff_time()
	if time < 0.0:
		_dealer.cancel_firearm_handoff()
		_finish_sale("Sale cancelled")
	elif time >= ArmsDealerAnimation.FIREARM_RELEASE_TIME:
		var delivered: bool = _buyer.buy_weapon(kind, int(offer.price))
		_dealer.complete_firearm_handoff(delivered)
		_finish_sale("%s equipped" % offer.name if delivered else "Sale unavailable")


func _finish_sale(message: String) -> void:
	shop_feedback = message
	if is_instance_valid(_buyer) and not _buyer._is_dead:
		_buyer.show_interaction_message(message)
	_buyer = null
	_pending_item = -1
	_handoff_started = false
	set_physics_process(false)
	if not _browsing:
		_dealer.close_shop_preview()


func _dealer_available() -> bool:
	return not _dealer.is_dead() and not _dealer.is_knocked_out() and not _dealer.is_flash_blind()


func _weapon_kind(item: int) -> PistolWeapon.Kind:
	return PistolWeapon.Kind.AR15 if item == Item.RIFLE else PistolWeapon.Kind.PISTOL
