extends Control

const RADIUS := 25.0
const RING_COLOR := Color("edf7ff")
const TRACK_COLOR := Color(0.55, 0.70, 0.78, 0.4)
const BACKGROUND := Color(0.042, 0.066, 0.085, 0.86)

@onready var _player := get_parent().get_parent() as CharacterBody3D
@onready var _carrier := _player.get_node("Camera3D/LootCarrier") as LootCarrier

var _progress := 0.0


func _process(_delta: float) -> void:
	var progress := _carrier.duffel_throw_progress
	visible = _player._is_local_player and progress > 0.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if visible and _progress != progress:
		_progress = progress
		queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS + 6.0, BACKGROUND, true, -1.0, true)
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 64, TRACK_COLOR, 3.0, true)
	draw_arc(Vector2.ZERO, RADIUS, -PI * 0.5, -PI * 0.5 + TAU * _progress, 64, RING_COLOR, 4.0, true)
	var font := get_theme_default_font()
	var text := "G"
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	draw_string(font, Vector2(-width * 0.5, 6.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, RING_COLOR)
