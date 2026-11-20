extends CanvasLayer
## Local cosmetic effect. Draws accumulate only while a joint is at the mouth.

const DRAW_INTERVAL := 4.0
const DRAW_HOLD := 1.2
const DOSE := 0.16
const RECOVERY_PER_SECOND := 0.0125
const EFFECT_SHADER := preload("res://scripts/presentation/joint_intoxication.gdshader")

var level: float = 0.0
var _visual_level: float = 0.0
var _mouth_time: float = 0.0
var _since_draw: float = DRAW_INTERVAL
var _phase: float = 0.0
var _screen: ColorRect


func _ready() -> void:
	layer = -5 # World effect renders before HUD, damage feedback and menus.
	_screen = ColorRect.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = EFFECT_SHADER
	_screen.material = material
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.hide()


func _process(delta: float) -> void:
	var player := get_parent()
	var local_view: bool = player._is_local_player and player.camera.current
	if not local_view:
		_screen.hide()
		return
	var drawing: bool = not player._is_dead and player._smoke_kind == 3 and player._smoke_state in [SmokingVisual.MOUTH, SmokingVisual.PINNED]
	advance(delta, drawing)
	_phase = fposmod(_phase + delta, TAU * 100.0)
	_visual_level = move_toward(_visual_level, level, delta * 0.25)
	_screen.visible = _visual_level > 0.001
	var material := _screen.material as ShaderMaterial
	material.set_shader_parameter("intensity", _visual_level)
	material.set_shader_parameter("phase", _phase)


func advance(delta: float, drawing: bool) -> void:
	_since_draw += delta
	level = maxf(0.0, level - RECOVERY_PER_SECOND * delta)
	_mouth_time = _mouth_time + delta if drawing else 0.0
	if drawing and _mouth_time >= DRAW_HOLD and _since_draw >= DRAW_INTERVAL:
		level = minf(1.0, level + DOSE)
		_since_draw = 0.0


func clear() -> void:
	level = 0.0
	_visual_level = 0.0
	_mouth_time = 0.0
	_since_draw = DRAW_INTERVAL
	_phase = 0.0
	_screen.hide()
	(_screen.material as ShaderMaterial).set_shader_parameter("intensity", 0.0)
