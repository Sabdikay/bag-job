class_name ZombieBarricade
extends StaticBody3D
## Breakable wooden doorway barricade with individual planks and E-to-repair cash rewards.

signal breached_changed(breached: bool)

const MAX_HP: float = 120.0
const HP_PER_PLANK: float = 30.0
const REPAIR_REWARD: int = 20
const HIT_STREAM: AudioStream = preload("res://assets/audio/zombie/barricade_hit.wav")
const REPAIR_STREAM: AudioStream = preload("res://assets/audio/zombie/barricade_repair.wav")

var hp: float = MAX_HP
var _planks: Array[Node3D] = []
var _center_blocker: CollisionShape3D
var _visual: Node3D
var _audio: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	add_to_group(&"zombie_barricades")
	collision_layer = 1
	collision_mask = 0
	_visual = get_node_or_null(^"Model") as Node3D
	_center_blocker = get_node_or_null(^"CenterBlocker") as CollisionShape3D
	if _visual != null:
		for i: int in range(1, 5):
			var plank := _visual.find_child("Plank%d" % i, true, false) as Node3D
			if plank != null:
				_planks.append(plank)
	_audio = AudioStreamPlayer3D.new()
	_audio.name = "BarricadeAudio"
	_audio.bus = &"SFX"
	_audio.max_distance = 22.0
	_audio.unit_size = 2.0
	add_child(_audio)
	_sync_state(false)


func is_breached() -> bool:
	return hp <= 0.0


func intact_planks() -> int:
	if hp <= 0.0:
		return 0
	return mini(_planks.size(), ceili(hp / HP_PER_PLANK))


func get_prompt() -> String:
	if hp < MAX_HP:
		return "E — Починить баррикаду (+$%d)  [%d/%d]" % [REPAIR_REWARD, intact_planks(), _planks.size()]
	return "Баррикада цела [%d/%d]" % [intact_planks(), _planks.size()]


func apply_zombie_hit(damage: float) -> void:
	if not multiplayer.is_server() or hp <= 0.0 or damage <= 0.0:
		return
	var was_breached := is_breached()
	hp = maxf(0.0, hp - damage)
	_play_sound(HIT_STREAM, _rng.randf_range(0.88, 1.12))
	_jolt_visual()
	_sync_state(was_breached != is_breached())


func interact(actor: Node3D) -> bool:
	if not multiplayer.is_server() or actor == null or hp >= MAX_HP:
		return false
	var was_breached := is_breached()
	hp = minf(MAX_HP, hp + HP_PER_PLANK)
	if "pocket_cash" in actor:
		actor.pocket_cash += REPAIR_REWARD
	_play_sound(REPAIR_STREAM, _rng.randf_range(0.95, 1.08))
	_jolt_visual()
	_sync_state(was_breached != is_breached())
	return true


func reset_barricade() -> void:
	var was_breached := is_breached()
	hp = MAX_HP
	_sync_state(was_breached != is_breached())


func _sync_state(emit_breach: bool) -> void:
	var planks_left := intact_planks()
	for i: int in _planks.size():
		_planks[i].visible = i < planks_left
	if _center_blocker != null:
		_center_blocker.set_deferred(&"disabled", is_breached())
	if emit_breach:
		breached_changed.emit(is_breached())


func _play_sound(stream: AudioStream, pitch: float) -> void:
	if _audio == null:
		return
	_audio.stream = stream
	_audio.pitch_scale = pitch
	_audio.play()


func _jolt_visual() -> void:
	if _visual == null:
		return
	_visual.position.z = 0.04
	var tw := create_tween()
	tw.tween_property(_visual, "position:z", 0.0, 0.14).set_trans(Tween.TRANS_SINE)
