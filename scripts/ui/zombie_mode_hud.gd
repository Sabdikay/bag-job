class_name ZombieModeHUD
extends CanvasLayer
## Night Zombie Mode HUD: subtle REC corner tag, wave/kills/cash counters, and SIGNAL LOST retry.

signal restart_requested
signal menu_requested

const BG := Color(0.04, 0.05, 0.06, 0.78)
const BORDER := Color(0.95, 0.72, 0.36, 0.45)
const ACCENT := Color("#ffc67c")
const DANGER := Color("#ff4c44")
const TEXT := Color("#eef1f3")
const MUTED := Color("#a8b2b9")

var _rec_label: Label
var _stats_label: Label
var _cash_label: Label
var _banner_label: Label
var _hint_label: Label
var _game_over_panel: CenterContainer
var _summary_label: Label
var _elapsed := 0.0
var _banner_time := 0.0


func _ready() -> void:
	layer = 6
	_build_ui()


func _process(delta: float) -> void:
	_elapsed += delta
	var total_sec := int(_elapsed)
	@warning_ignore("integer_division")
	var mins := (total_sec / 60) % 60
	var secs := total_sec % 60
	var rec_dot := "●" if fmod(_elapsed, 1.0) < 0.55 else "○"
	_rec_label.text = "%s REC  NIGHT OPS // %02d:%02d" % [rec_dot, mins, secs]
	if _banner_time > 0.0:
		_banner_time = maxf(0.0, _banner_time - delta)
		_banner_label.modulate.a = clampf(_banner_time / 0.8, 0.0, 1.0)
		if _banner_time <= 0.0:
			_banner_label.hide()


func _unhandled_input(event: InputEvent) -> void:
	if _game_over_panel.visible and event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_R:
			get_viewport().set_input_as_handled()
			restart_requested.emit()


func _build_ui() -> void:
	var top_left := PanelContainer.new()
	top_left.position = Vector2(24, 24)
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left.add_theme_stylebox_override("panel", _card_style())
	add_child(top_left)

	var left_box := VBoxContainer.new()
	left_box.add_theme_constant_override("separation", 4)
	left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left.add_child(left_box)

	_rec_label = Label.new()
	_rec_label.add_theme_color_override("font_color", DANGER)
	_rec_label.add_theme_font_size_override("font_size", 13)
	left_box.add_child(_rec_label)

	_stats_label = Label.new()
	_stats_label.add_theme_color_override("font_color", TEXT)
	_stats_label.add_theme_font_size_override("font_size", 17)
	left_box.add_child(_stats_label)

	var top_right := PanelContainer.new()
	top_right.anchor_left = 1.0
	top_right.anchor_right = 1.0
	top_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_right.offset_left = -360.0
	top_right.offset_top = 24.0
	top_right.offset_right = -24.0
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.add_theme_stylebox_override("panel", _card_style())
	add_child(top_right)

	var right_box := VBoxContainer.new()
	right_box.add_theme_constant_override("separation", 4)
	right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.add_child(right_box)

	_cash_label = Label.new()
	_cash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cash_label.add_theme_color_override("font_color", ACCENT)
	_cash_label.add_theme_font_size_override("font_size", 18)
	right_box.add_child(_cash_label)

	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_label.add_theme_color_override("font_color", MUTED)
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.text = "[V] Фонарь: ВКЛ  ·  [T] Обвесы  ·  [E] Магазин"
	right_box.add_child(_hint_label)

	_banner_label = Label.new()
	_banner_label.anchor_left = 0.5
	_banner_label.anchor_right = 0.5
	_banner_label.offset_left = -280.0
	_banner_label.offset_top = 112.0
	_banner_label.offset_right = 280.0
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_color_override("font_color", ACCENT)
	_banner_label.add_theme_font_size_override("font_size", 26)
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_label.hide()
	add_child(_banner_label)

	_game_over_panel = CenterContainer.new()
	_game_over_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over_panel.hide()
	add_child(_game_over_panel)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 0)
	card.add_theme_stylebox_override("panel", _card_style(Color(0.05, 0.03, 0.03, 0.94), DANGER))
	_game_over_panel.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var dead_title := Label.new()
	dead_title.text = "SIGNAL LOST // ВЫ ПОГИБЛИ"
	dead_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dead_title.add_theme_color_override("font_color", DANGER)
	dead_title.add_theme_font_size_override("font_size", 24)
	vbox.add_child(dead_title)

	_summary_label = Label.new()
	_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_label.add_theme_color_override("font_color", TEXT)
	_summary_label.add_theme_font_size_override("font_size", 16)
	vbox.add_child(_summary_label)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	vbox.add_child(buttons)

	var retry := Button.new()
	retry.text = "Начать заново [R]"
	retry.custom_minimum_size = Vector2(180, 40)
	retry.pressed.connect(func() -> void: restart_requested.emit())
	buttons.add_child(retry)

	var menu_btn := Button.new()
	menu_btn.text = "Меню [ESC]"
	menu_btn.custom_minimum_size = Vector2(140, 40)
	menu_btn.pressed.connect(func() -> void: menu_requested.emit())
	buttons.add_child(menu_btn)


var _last_stats_text := ""
var _last_cash_text := ""
var _last_hint_text := ""


func update_stats(wave: int, remaining: int, kills: int, headshots: int, cash: int, flashlight_on: bool, phase_code: int = -1, phase_timer: float = 0.0) -> void:
	var next_stats: String
	var next_hint: String
	if phase_code == ZombieModeController.Phase.BREAK:
		next_stats = "Волна: %d   ·   Закупка: %d сек   ·   Убито: %d (%d в голову)" % [wave, maxi(1, ceili(phase_timer)), kills, headshots]
		next_hint = "[V] Фонарь: %s  ·  [T] Обвесы  ·  [E] Магазин  ·  [Enter] Начать волну" % ("ВКЛ" if flashlight_on else "ВЫКЛ")
	else:
		next_stats = "Волна: %d   ·   Осталось: %d   ·   Убито: %d (%d в голову)" % [wave, remaining, kills, headshots]
		next_hint = "[V] Фонарь: %s  ·  [T] Обвесы  ·  [E] Магазин" % ("ВКЛ" if flashlight_on else "ВЫКЛ")
	var next_cash := "КЭШ: $%d" % cash
	if _last_stats_text != next_stats:
		_last_stats_text = next_stats
		_stats_label.text = next_stats
	if _last_hint_text != next_hint:
		_last_hint_text = next_hint
		_hint_label.text = next_hint
	if _last_cash_text != next_cash:
		_last_cash_text = next_cash
		_cash_label.text = next_cash


func show_banner(text: String, duration: float = 3.2) -> void:
	_banner_label.text = text
	_banner_label.modulate.a = 1.0
	_banner_label.show()
	_banner_time = duration


func show_game_over(wave: int, kills: int, headshots: int) -> void:
	_summary_label.text = "Пережито волн: %d\nУбито зомби: %d   ·   В голову: %d" % [maxi(0, wave - 1), kills, headshots]
	_game_over_panel.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func hide_game_over() -> void:
	_game_over_panel.hide()
	_elapsed = 0.0


func _card_style(bg: Color = BG, border: Color = BORDER) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(12)
	return style
