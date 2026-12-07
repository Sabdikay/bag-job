class_name ZombieArmoryMenu
extends CanvasLayer
## Dark tactical shop overlay opened from ZombieArmoryCrate via E.

signal closed

const PANEL_BG := Color(0.055, 0.067, 0.082, 0.94)
const BORDER := Color(0.95, 0.72, 0.36, 0.45)
const ACCENT := Color("#ffc67c")
const TEXT := Color("#eef1f3")
const MUTED := Color("#9ca6ad")

var _buyer: CharacterBody3D
var _crate: ZombieArmoryCrate
var _backdrop: ColorRect
var _panel: PanelContainer
var _cash_label: Label
var _status_label: Label
var _list: VBoxContainer
var _rows: Array[Button] = []
var _item_ids: Array[int] = []


func _ready() -> void:
	layer = 14
	visible = false
	_build_ui()


func open_for(buyer: CharacterBody3D, crate: ZombieArmoryCrate) -> bool:
	if buyer == null or crate == null:
		return false
	_buyer = buyer
	_crate = crate
	_rebuild_rows()
	_status_label.text = "Выберите снаряжение или припасы"
	_refresh()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _buyer.has_method("set_interaction_menu_open"):
		_buyer.set_interaction_menu_open(true)
	return true


func close_menu() -> void:
	if not visible:
		return
	visible = false
	if is_instance_valid(_buyer) and _buyer.has_method("set_interaction_menu_open"):
		_buyer.set_interaction_menu_open(false)
	var settings := get_node_or_null("/root/SettingsMenu")
	if settings == null or not settings.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_buyer = null
	_crate = null
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_E):
		get_viewport().set_input_as_handled()
		close_menu()


func _process(_delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(_buyer) or not is_instance_valid(_crate) or _buyer.get("_is_dead") \
			or _buyer.global_position.distance_to(_crate.global_position) > 4.2:
		close_menu()
		return
	_refresh()


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.01, 0.02, 0.025, 0.62)
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(580, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 12)
	_panel.add_child(root_box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	root_box.add_child(header)

	var title := Label.new()
	title.text = "ПОЛЕВОЙ АРСЕНАЛ // ZOMBIE OPS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", ACCENT)
	title.add_theme_font_size_override("font_size", 20)
	header.add_child(title)

	_cash_label = Label.new()
	_cash_label.add_theme_color_override("font_color", TEXT)
	_cash_label.add_theme_font_size_override("font_size", 18)
	header.add_child(_cash_label)

	var close_btn := Button.new()
	close_btn.text = "Закрыть [ESC]"
	close_btn.pressed.connect(close_menu)
	header.add_child(close_btn)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	root_box.add_child(_list)

	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", MUTED)
	_status_label.add_theme_font_size_override("font_size", 14)
	root_box.add_child(_status_label)


func _rebuild_rows() -> void:
	for child: Node in _list.get_children():
		child.queue_free()
	_rows.clear()
	_item_ids.clear()
	if _crate == null:
		return
	for offer: Dictionary in _crate.get_shop_offers():
		var item_id: int = int(offer.id)
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 36)
		btn.pressed.connect(_on_item_pressed.bind(item_id))
		_list.add_child(btn)
		_rows.append(btn)
		_item_ids.append(item_id)


func _on_item_pressed(item_id: int) -> void:
	if not visible or _crate == null or _buyer == null:
		return
	_status_label.text = _crate.buy_shop_item(_buyer, item_id)
	_refresh()


func _refresh() -> void:
	if _buyer == null or _crate == null:
		return
	var cash: int = int(_buyer.get("pocket_cash"))
	_cash_label.text = "Кэш: $%d   " % cash
	var offers := _crate.get_shop_offers()
	for i: int in mini(offers.size(), _rows.size()):
		var offer := offers[i]
		var btn := _rows[i]
		var item_id := int(offer.id)
		var price := int(offer.price)
		var owned := _crate.owns_shop_item(_buyer, item_id)
		var label_text := String(offer.label)
		if owned:
			btn.text = "%s   [ЕСТЬ]" % label_text
			btn.disabled = true
		elif cash < price:
			btn.text = "%s   ·   $%d (не хватает $%d)" % [label_text, price, price - cash]
			btn.disabled = true
		else:
			btn.text = "%s   ·   $%d" % [label_text, price]
			btn.disabled = false
