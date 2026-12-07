class_name ZombieFlickerLight
extends Light3D
## Subtle industrial lamp flicker and emergency beacon pulse for night quarantine scenes.

@export var flicker_enabled := true
@export var pulse_mode := false
@export var flicker_speed := 7.0
@export var min_scale := 0.18

var _base_energy := 1.0
var _t := 0.0
var _phase := 0.0


func _ready() -> void:
	_base_energy = light_energy
	_phase = float(abs(get_instance_id() % 113)) * 0.27


func _process(delta: float) -> void:
	if not flicker_enabled:
		return
	_t += delta
	if pulse_mode:
		var s := 0.5 + 0.5 * sin((_t + _phase) * 2.4)
		light_energy = _base_energy * lerpf(0.12, 1.0, s * s)
		return
	var wave := sin((_t + _phase) * flicker_speed) * 0.5 + sin((_t + _phase) * 19.3) * 0.5
	var burst := 1.0
	if fmod(_t + _phase * 0.3, 6.4) > 5.95:
		burst = min_scale if wave < 0.15 else 0.72
	light_energy = _base_energy * clampf(0.92 + wave * 0.08, 0.78, 1.06) * burst
