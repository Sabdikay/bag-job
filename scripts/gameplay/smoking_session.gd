extends Node
## Host-owned cosmetic consumption. Clients send gestures, never puff counts.

const JOINT_PUFFS := 7
const CIGAR_PUFFS := 10
const DRAW_INTERVAL := 4.0

var kind: int = 0
var state: int = SmokingVisual.OFF
var puffs: int = 0
var puff_serial: int = 0
var exhale_serial: int = 0
var _next_draw: float = 0.0
var _exhale_in: float = -1.0
var _finish_in: float = -1.0
var _since_puff: float = DRAW_INTERVAL


func request(choice: int, next_state: int) -> void:
	if not multiplayer.is_server():
		return
	var player := get_parent()
	if player._is_dead or player._held_furniture() != null:
		return
	if next_state == SmokingVisual.HAND and player._is_pistol_drawn():
		var weapon: PistolWeapon = player._pistol
		if PistolWeapon.uses_long_gun_pose(player.equipped_weapon_kind) or weapon.get_magazine_reload_time() >= 0.0 \
				or (weapon is RevolverWeapon and weapon.revolver.is_reloading()):
			next_state = SmokingVisual.MOUTH
	if choice != kind or state == SmokingVisual.OFF:
		kind = choice
		state = SmokingVisual.OFF
		puffs = 0
		_exhale_in = -1
		_next_draw = 0
		_finish_in = -1
		_since_puff = DRAW_INTERVAL
	var was_drawing := state in [SmokingVisual.MOUTH, SmokingVisual.PINNED]
	var drawing := next_state in [SmokingVisual.MOUTH, SmokingVisual.PINNED]
	state = next_state
	if was_drawing and not drawing:
		_exhale_in = -1
		exhale_serial += 1
	if drawing and not was_drawing and _since_puff >= 0.65:
		_consume()
	_publish()


func _consume() -> void:
	if _finish_in >= 0:
		return
	puffs += 1
	puff_serial += 1
	_since_puff = 0
	_next_draw = DRAW_INTERVAL
	_exhale_in = 1.15
	if puffs >= (JOINT_PUFFS if kind == 3 else CIGAR_PUFFS):
		_finish_in = 1.65


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or state == SmokingVisual.OFF:
		return
	_since_puff += delta
	if _exhale_in >= 0:
		_exhale_in -= delta
		if _exhale_in < 0:
			exhale_serial += 1
			_publish()
	if _finish_in >= 0:
		_finish_in -= delta
		if _finish_in < 0:
			state = SmokingVisual.OFF
			_publish()
		return
	if state in [SmokingVisual.MOUTH, SmokingVisual.PINNED]:
		_next_draw -= delta
		if _next_draw <= 0:
			_consume()
			_publish()


func _publish() -> void:
	get_parent()._publish_smoking_state(kind, state, puffs, puff_serial, exhale_serial)


func clear() -> void:
	kind = 0
	state = SmokingVisual.OFF
	puffs = 0
	puff_serial = 0
	exhale_serial = 0
	_next_draw = 0
	_exhale_in = -1
	_finish_in = -1
	_since_puff = DRAW_INTERVAL
