class_name CashPackingStation
extends StaticBody3D
## Host-owned checkpoints. A client sends held input, never elapsed time or value.

const BATCHES: int = 4
const BATCH_SECONDS: float = 1.0
const ZIP_SECONDS: float = 0.8
const INPUT_TIMEOUT_MS: int = 350

var packed_batches: int = 0
var stage_progress: float = 0.0
var operator_peer_id: int = 0
var sealed: bool = false
var _operator: WeakRef
var _last_work_ms: int = 0


func _physics_process(_delta: float) -> void:
	if not multiplayer.is_server() or operator_peer_id == 0:
		return
	var actor: Node = _operator.get_ref() if _operator != null else null
	if not is_instance_valid(actor) or not actor.is_inside_tree() or Time.get_ticks_msec() - _last_work_ms > INPUT_TIMEOUT_MS:
		_cancel()


func work(actor: CharacterBody3D, delta: float) -> bool:
	if not multiplayer.is_server() or sealed or not is_finite(delta) or delta <= 0.0:
		return false
	if not actor.can_pack_cash(self):
		cancel_for(actor)
		return false
	var current: Node = _operator.get_ref() if _operator != null else null
	if is_instance_valid(current) and current != actor:
		return false
	_operator = weakref(actor)
	operator_peer_id = actor.owner_peer_id
	_last_work_ms = Time.get_ticks_msec()
	var duration: float = ZIP_SECONDS if packed_batches == BATCHES else BATCH_SECONDS
	stage_progress = minf(1.0, stage_progress + minf(delta, 0.05) / duration)
	if stage_progress >= 1.0:
		stage_progress = 0.0
		if packed_batches < BATCHES:
			packed_batches += 1
		else:
			sealed = true
			operator_peer_id = 0
			_operator = null
	return true


func cancel_for(actor: Node) -> void:
	if not multiplayer.is_server():
		return
	if _operator != null and _operator.get_ref() == actor:
		_cancel()


func _cancel() -> void:
	stage_progress = 0.0
	operator_peer_id = 0
	_operator = null


func get_prompt() -> String:
	if sealed:
		return "PACKED — pick up the duffel"
	if packed_batches == BATCHES:
		return "HOLD E — Zip the duffel"
	return "HOLD E — Pack cash   /   %d of %d loads packed" % [packed_batches, BATCHES]


func reset_packing() -> void:
	if not multiplayer.is_server():
		return
	_cancel()
	packed_batches = 0
	sealed = false
	($Duffel as CarryableLoot).reset_to_spawn()
