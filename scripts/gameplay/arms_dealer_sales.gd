class_name ArmsDealerSales
extends StaticBody3D
## Direct grenade sales through the dealer's existing interaction collider.

const PRICE := 50
const HANDOFF_REACH := 3.5

@onready var _dealer := get_parent() as ArmsDealerAnimation

var _offer: int = GrenadeModel.Kind.FRAG
var _buyer: CharacterBody3D


func _ready() -> void:
	set_physics_process(false)


func get_prompt() -> String:
	if not _dealer_available():
		return "Arms Dealer unavailable"
	if _dealer.grenade_handoff_time() >= 0.0:
		return "Arms Dealer · Handing over %s" % GrenadeModel.LABELS[_offer]
	return "E  Buy %s $%d    ·    Shift+E  Next grenade" % [GrenadeModel.LABELS[_offer], PRICE]


func interact(actor: CharacterBody3D, next_offer: bool = false) -> bool:
	if not multiplayer.is_server() or not _dealer_available() or is_instance_valid(_buyer) or _dealer.grenade_handoff_time() >= 0.0:
		return false
	if not is_instance_valid(actor) or actor._is_dead or not actor._is_valid_interaction_target(self):
		return false
	if not _clear_handoff_to(actor):
		return false
	if next_offer:
		_offer = (_offer + 1) % GrenadeModel.LABELS.size()
		return true
	if actor.pocket_cash < PRICE:
		actor.show_interaction_message("Need $%d in pocket cash" % PRICE)
		return false
	if not _dealer.begin_grenade_handoff(_offer):
		return false
	_buyer = actor
	set_physics_process(true)
	actor.show_interaction_message("Arms Dealer · Handing over %s" % GrenadeModel.LABELS[_offer])
	return true


func _physics_process(_delta: float) -> void:
	var time := _dealer.grenade_handoff_time()
	if not multiplayer.is_server() or time < 0.0 or not _dealer_available() or not is_instance_valid(_buyer) or _buyer._is_dead or not _clear_handoff_to(_buyer):
		_dealer.cancel_grenade_handoff()
		if is_instance_valid(_buyer) and not _buyer._is_dead:
			_buyer.show_interaction_message("Grenade sale cancelled")
		_finish_sale()
	elif time >= ArmsDealerAnimation.GRENADE_RELEASE_TIME:
		_buyer.add_grenade(_offer, PRICE)
		_finish_sale()


func _finish_sale() -> void:
	_buyer = null
	set_physics_process(false)


func _dealer_available() -> bool:
	return not _dealer.is_dead() and not _dealer.is_knocked_out() and not _dealer.is_flash_blind()


func _clear_handoff_to(actor: CharacterBody3D) -> bool:
	if actor.get_world_3d() != get_world_3d() or actor.global_position.distance_squared_to(global_position) > HANDOFF_REACH * HANDOFF_REACH:
		return false
	var eye: Vector3 = actor.camera.global_position
	var chest := global_position + Vector3.UP * 1.2
	if GrenadeBurst.blocks_sight(self, chest, eye):
		actor.show_interaction_message("Dealer cannot see you through the smoke")
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, chest, 1 | CarryableLoot.PHYSICS_LAYER, [actor.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == self
