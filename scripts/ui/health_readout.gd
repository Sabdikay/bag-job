extends Control
## Local health number and meter, driven by the player's health_changed signal.

const SIZE := Vector2(104, 40)
const TRACK := Rect2(10, 31, 84, 3)
const INK := Color("#f2eee6")
const HEALTHY := Color("#e8bd78")
const LOW := Color("#ff9a85")

var _plate := StyleBoxFlat.new()
var _font := FontVariation.new()
var _health: int
var _fraction: float
var _trail: float


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	_plate.bg_color = Color(0.035, 0.05, 0.065, 0.88)
	_plate.set_corner_radius_all(5)
	_font.base_font = ThemeDB.fallback_font
	_font.variation_embolden = 0.45
	set_process(false)


func set_health(value: float, maximum: float) -> void:
	var current := clampf(value, 0.0, maxf(maximum, 0.0))
	_health = ceili(current)
	_fraction = current / maximum if maximum > 0.0 else 0.0
	_trail = maxf(_trail, _fraction)
	set_process(_trail > _fraction)
	queue_redraw()


func _process(delta: float) -> void:
	_trail = move_toward(_trail, _fraction, delta * 2.6)
	queue_redraw()
	set_process(_trail > _fraction)


func _draw() -> void:
	var tone := LOW if _fraction <= 0.25 else HEALTHY
	draw_style_box(_plate, Rect2(Vector2.ZERO, SIZE))
	draw_rect(Rect2(11, 15, 13, 3), tone)
	draw_rect(Rect2(16, 10, 3, 13), tone)
	draw_string(_font, Vector2(33, 25), str(_health), HORIZONTAL_ALIGNMENT_LEFT, -1, 24,
		LOW if _fraction <= 0.25 else INK)
	draw_rect(TRACK, Color(INK, 0.2))
	draw_rect(Rect2(TRACK.position, Vector2(TRACK.size.x * _trail, TRACK.size.y)), Color(tone, 0.4))
	draw_rect(Rect2(TRACK.position, Vector2(TRACK.size.x * _fraction, TRACK.size.y)), tone)
