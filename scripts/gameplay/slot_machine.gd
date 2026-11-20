class_name SlotMachine
extends StaticBody3D
## The host owns the wager, reel stops and payout. Local cabinet animation only displays them.

signal wager_resolved(message: String, wager: int, payout: int)

enum Symbol { LEMON, CHERRY, BELL, BAR, DIAMOND, SEVEN }

const STRIP: Array[int] = [
	Symbol.LEMON, Symbol.BELL, Symbol.CHERRY, Symbol.LEMON,
	Symbol.BAR, Symbol.CHERRY, Symbol.LEMON, Symbol.DIAMOND,
	Symbol.CHERRY, Symbol.BELL, Symbol.LEMON, Symbol.SEVEN,
	Symbol.CHERRY, Symbol.BAR, Symbol.BELL, Symbol.LEMON,
]
const TRIPLE_PAYOUTS: Array[int] = [5, 8, 12, 25, 60, 100]
const SYMBOL_NAMES: Array[String] = ["Lemons", "Cherries", "Bells", "Bars", "Diamonds", "Sevens"]
const REEL_STEP_TIME := 0.24
const FIRST_STOP_TIME := 1.28
const SPIN_TIME := FIRST_STOP_TIME + 2 * REEL_STEP_TIME
const WALLET_LIMIT := 999_999_999_999
const MAX_REACH := 2.75

@onready var _cabinet := $Cabinet
@onready var _timer := $SpinTimer as Timer

var busy: bool = false
var _buyer: CharacterBody3D
var _wager: int = 0
var _payout: int = 0
var _stops := Vector3i(11, 0, 2)
var _entropy := Crypto.new()


func _ready() -> void:
	_timer.timeout.connect(_finish_spin)


func get_prompt() -> String:
	return "E — Lucky Sevens"


func focus_point() -> Vector3:
	return to_global(Vector3(0.0, 1.34, 0.23))


func can_reach(actor: CharacterBody3D) -> bool:
	if not is_instance_valid(actor) or not actor.is_inside_tree() or actor._is_dead or actor._safe_carrying:
		return false
	if actor.get_world_3d() != get_world_3d() or (actor.loot_carrier != null and actor.loot_carrier.has_load()):
		return false
	var eye := to_local((actor.camera as Camera3D).global_position)
	return eye.z > 0.35 and eye.distance_squared_to(Vector3(0.0, 1.34, 0.27)) <= MAX_REACH * MAX_REACH


func interact(actor: CharacterBody3D) -> bool:
	if not multiplayer.is_server() or _world() == null or not can_reach(actor) or not actor._is_valid_interaction_target(self):
		return false
	var generation := _generation()
	if actor.owner_peer_id == multiplayer.get_unique_id():
		_open_menu(generation)
	else:
		_open_menu.rpc_id(actor.owner_peer_id, generation)
	return true


func request_spin(wager: int) -> void:
	if multiplayer.is_server():
		_accept_spin(multiplayer.get_unique_id(), wager, _generation())
	else:
		_request_spin.rpc_id(1, wager, _generation())


@rpc("authority", "call_remote", "reliable")
func _open_menu(generation: int) -> void:
	if generation == _generation():
		var menu := _world().get_node_or_null("SlotMachineMenu")
		if menu != null:
			menu.open_for(_player(multiplayer.get_unique_id()), self)


@rpc("any_peer", "call_remote", "reliable")
func _request_spin(wager: int, generation: int) -> void:
	if multiplayer.is_server():
		_accept_spin(multiplayer.get_remote_sender_id(), wager, generation)


func _accept_spin(peer_id: int, wager: int, generation: int) -> void:
	var buyer := _player(peer_id)
	if generation != _generation() or not is_instance_valid(buyer) or _world()._restart_pending:
		return
	if not can_reach(buyer) or not buyer._is_valid_interaction_target(self):
		_report(peer_id, "Move in front of the machine to spin.", 0, 0)
		return
	if busy:
		_report(peer_id, "The reels are already spinning.", 0, 0)
		return
	if wager <= 0 or wager > buyer.pocket_cash:
		_report(peer_id, "Enter a wager within your pocket cash.", 0, 0)
		return
	# Sixteen stops divide the byte range evenly, giving each stop the same chance.
	var entropy := _entropy.generate_random_bytes(3)
	if entropy.size() != 3:
		_report(peer_id, "The machine is temporarily unavailable.", 0, 0)
		return
	_stops = Vector3i(entropy[0] % STRIP.size(), entropy[1] % STRIP.size(), entropy[2] % STRIP.size())
	_buyer = buyer
	_wager = wager
	buyer.pocket_cash -= wager
	_payout = mini(mini(wager, WALLET_LIMIT) * payout_multiplier(_stops), maxi(0, WALLET_LIMIT - buyer.pocket_cash))
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_show_spin(_stops, generation)
	else:
		_show_spin.rpc(_stops, generation)
	_timer.start(SPIN_TIME)


@rpc("authority", "call_local", "reliable")
func _show_spin(stops: Vector3i, generation: int) -> void:
	if generation == _generation():
		_stops = stops
		busy = true
		_cabinet.spin(stops)


func _finish_spin() -> void:
	var wager := _wager
	var payout := _payout
	_wager = 0
	_payout = 0
	var paid: bool = is_instance_valid(_buyer) and not _buyer._is_dead
	if paid:
		payout = mini(payout, maxi(0, WALLET_LIMIT - _buyer.pocket_cash))
		_buyer.pocket_cash += payout
		_report(_buyer.owner_peer_id, "", wager, payout)
	_buyer = null
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_show_result(_stops, paid and payout > wager, _generation())
	else:
		_show_result.rpc(_stops, paid and payout > wager, _generation())


@rpc("authority", "call_local", "reliable")
func _show_result(stops: Vector3i, won: bool, generation: int) -> void:
	if generation == _generation():
		_stops = stops
		busy = false
		_cabinet.settle(stops, won)


func _report(peer_id: int, message: String, wager: int, payout: int) -> void:
	if peer_id == multiplayer.get_unique_id():
		_wager_result(message, wager, payout, _generation())
	else:
		_wager_result.rpc_id(peer_id, message, wager, payout, _generation())


@rpc("authority", "call_remote", "reliable")
func _wager_result(message: String, wager: int, payout: int, generation: int) -> void:
	if generation == _generation():
		wager_resolved.emit(message, wager, payout)


static func payout_multiplier(stops: Vector3i) -> int:
	var first := STRIP[stops.x]
	var second := STRIP[stops.y]
	var third := STRIP[stops.z]
	if first == second and second == third:
		return TRIPLE_PAYOUTS[first]
	return int(first == second or first == third or second == third)


func _world() -> NetworkWorld:
	return get_tree().current_scene as NetworkWorld


func _generation() -> int:
	return _world().round_generation


func _player(peer_id: int) -> CharacterBody3D:
	return _world()._peer_players.get(peer_id) as CharacterBody3D
