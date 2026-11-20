extends Control

const STRIDE := 186.0
const INK := Color("#252230")
@onready var _bar := _bar_style()

var stop := 0.0:
	set(value):
		stop = value
		queue_redraw()


func _draw() -> void:
	var middle := size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color("#faf0d6"))
	var near_stop := int(floorf(stop))
	for offset: int in range(-1, 3):
		var index := near_stop + offset
		var center := Vector2(middle.x, middle.y + (index - stop) * STRIDE)
		draw_line(Vector2(0, center.y - STRIDE * 0.5), Vector2(size.x, center.y - STRIDE * 0.5), Color("#cbbb97"), 2.0)
		_draw_symbol(SlotMachine.STRIP[posmod(index, SlotMachine.STRIP.size())], center)
	# Diffuse shadow on the curved paper at the top and foot of the window.
	for band: int in 24:
		var tone := Color(0.16, 0.097, 0.075, pow(1.0 - band / 24.0, 2.0) * 0.52)
		draw_rect(Rect2(0, band * 3.0, size.x, 3.1), tone)
		draw_rect(Rect2(0, size.y - (band + 1) * 3.0, size.x, 3.1), tone)
	draw_rect(Rect2(10.0, 2.0, 3.0, size.y - 4.0), Color(1, 1, 1, 0.48))


func _draw_symbol(symbol: int, point: Vector2) -> void:
	draw_set_transform(point)
	match symbol:
		SlotMachine.Symbol.SEVEN:
			var seven := PackedVector2Array([Vector2(-54, -54), Vector2(60, -54), Vector2(60, -28),
				Vector2(11, 57), Vector2(-31, 57), Vector2(18, -26), Vector2(-54, -26)])
			draw_colored_polygon(seven, Color("#d62745"))
			_outline(seven, Color("#8f2438"), 7.0)
			draw_line(Vector2(-43, -44), Vector2(42, -44), Color("#ff9a83"), 5.0, true)
		SlotMachine.Symbol.LEMON:
			draw_set_transform(point, -0.32, Vector2(1.32, 0.9))
			draw_circle(Vector2.ZERO, 48.0, Color("#d88821"), true, -1.0, true)
			draw_circle(Vector2(0, -4), 42.0, Color("#f3c237"), true, -1.0, true)
			draw_arc(Vector2(0, -4), 33.0, 3.65, 5.2, 16, Color("#ffed8a"), 6.0, true)
			draw_circle(Vector2(-48, 0), 8, Color("#dc9a28"), true, -1.0, true)
			draw_colored_polygon(PackedVector2Array([Vector2(31, -29), Vector2(45, -55), Vector2(72, -59), Vector2(62, -39)]), Color("#4f8960"))
		SlotMachine.Symbol.CHERRY:
			draw_polyline(PackedVector2Array([Vector2(-31, 18), Vector2(-12, -14), Vector2(17, -51), Vector2(31, 13)]), Color("#4e683c"), 8.0, true)
			draw_colored_polygon(PackedVector2Array([Vector2(12, -43), Vector2(39, -56), Vector2(67, -52), Vector2(43, -34)]), Color("#568653"))
			_cherry(Vector2(-29, 23), 31.0)
			_cherry(Vector2(29, 24), 34.0)
		SlotMachine.Symbol.BELL:
			var bell := PackedVector2Array([Vector2(-16, -55), Vector2(17, -55), Vector2(34, -40),
				Vector2(44, 11), Vector2(62, 29), Vector2(56, 43), Vector2(-56, 43),
				Vector2(-62, 29), Vector2(-43, 11), Vector2(-34, -40)])
			draw_circle(Vector2(0, 40), 16, Color("#a7682a"), true, -1.0, true)
			draw_colored_polygon(bell, Color("#e9ad40"))
			_outline(bell, Color("#aa7532"), 5.0)
			draw_line(Vector2(-49, 29), Vector2(50, 29), Color("#ffe088"), 9.0, true)
			draw_line(Vector2(-15, -41), Vector2(-24, -12), Color("#ffe088"), 8.0, true)
		SlotMachine.Symbol.BAR:
			draw_style_box(_bar, Rect2(-75, -44, 150, 88))
			var font := ThemeDB.fallback_font
			var width := font.get_string_size("BAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 57).x
			draw_string(font, Vector2(-width * 0.5, 19), "BAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 57, Color("#fff2cf"))
		SlotMachine.Symbol.DIAMOND:
			var gem := PackedVector2Array([Vector2(-69, -19), Vector2(-43, -51), Vector2(43, -51),
				Vector2(69, -19), Vector2(0, 55)])
			draw_colored_polygon(gem, Color("#54bad0"))
			draw_colored_polygon(PackedVector2Array([gem[0], gem[1], Vector2(0, -19), gem[3]]), Color("#92e2e0"))
			draw_colored_polygon(PackedVector2Array([Vector2(0, -19), gem[3], gem[4]]), Color("#278ea7"))
			draw_line(gem[0], gem[3], Color("#defbf3"), 4.0, true)
			_outline(gem, Color("#366d80"), 5.0)
	draw_set_transform(Vector2.ZERO)


func _cherry(center: Vector2, radius: float) -> void:
	draw_circle(center, radius, Color("#8e2640"), true, -1.0, true)
	draw_circle(center - Vector2(1, 4), radius - 4.0, Color("#dc3950"), true, -1.0, true)
	draw_arc(center - Vector2(1, 4), radius - 11.0, 3.4, 4.6, 12, Color("#ff9c9c"), 5.0, true)


func _outline(outline: PackedVector2Array, color: Color, width: float) -> void:
	var loop := outline.duplicate()
	loop.append(outline[0])
	draw_polyline(loop, color, width, true)


func _bar_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = INK
	style.border_color = Color("#a87944")
	style.set_border_width_all(5)
	style.set_corner_radius_all(13)
	return style
