class_name DealerShop
extends CanvasLayer

var _buyer: CharacterBody3D
var _vendor: Node3D
var _offers: Array[Dictionary]
var _selected: int = 0
var _previous_mouse_mode: Input.MouseMode
var _title: Label
var _cash: Label
var _status: Label
var _list: VBoxContainer
var _buy: Button


func _ready() -> void:
	layer = 15
	hide()
	var wash := ColorRect.new()
	wash.color = Color(0.02, 0.03, 0.04, 0.14)
	add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	panel.position.x -= 350
	panel.custom_minimum_size.x = 322
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#171d22")
	frame.border_color = Color("#5c5142")
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(8)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_content_margin(side, 16.0)
	panel.add_theme_stylebox_override(&"panel", frame)
	var content := VBoxContainer.new()
	content.add_theme_constant_override(&"separation", 10)
	panel.add_child(content)
	_title = Label.new()
	_title.add_theme_font_size_override(&"font_size", 22)
	content.add_child(_title)
	_cash = Label.new()
	_cash.add_theme_color_override(&"font_color", Color("#f4ab55"))
	content.add_child(_cash)
	_list = VBoxContainer.new()
	content.add_child(_list)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_status)
	var actions := HBoxContainer.new()
	content.add_child(actions)
	_buy = Button.new()
	_buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buy.text = "Buy"
	_buy.pressed.connect(_buy_selected)
	actions.add_child(_buy)
	var close := Button.new()
	close.text = "Close [Esc]"
	close.pressed.connect(close_shop)
	actions.add_child(close)


func open_for(buyer: CharacterBody3D, vendor: Node3D) -> bool:
	if visible or not vendor.can_shop(buyer):
		return false
	_buyer = buyer
	_vendor = vendor
	_offers = vendor.shop_offers()
	_title.text = vendor.shop_name()
	_status.text = ""
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var group := ButtonGroup.new()
	for index: int in _offers.size():
		var item := _offers[index]
		var row := Button.new()
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size.y = 34
		row.toggle_mode = true
		row.button_group = group
		row.text = "%s   ·   $%d" % [item.name, item.price]
		var selected_style := StyleBoxFlat.new()
		selected_style.bg_color = Color("#3a3228")
		selected_style.border_color = Color("#d9a565")
		selected_style.border_width_left = 3
		selected_style.content_margin_left = 9.0
		row.add_theme_stylebox_override(&"pressed", selected_style)
		row.pressed.connect(_select.bind(index))
		_list.add_child(row)
	_previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_buyer.set_interaction_menu_open(true)
	show()
	_select(0)
	return true


func close_shop() -> void:
	if not visible:
		return
	hide()
	if is_instance_valid(_vendor) and _vendor.has_method("close_shop_preview"):
		_vendor.close_shop_preview()
	if is_instance_valid(_buyer):
		_buyer.set_interaction_menu_open(false)
	_buyer = null
	_vendor = null
	Input.mouse_mode = _previous_mouse_mode


func _exit_tree() -> void:
	if visible:
		Input.mouse_mode = _previous_mouse_mode


func _input(event: InputEvent) -> void:
	if visible and not event.is_echo() and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"interact")):
		get_viewport().set_input_as_handled()
		close_shop()


func _process(_delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(_buyer) or not is_instance_valid(_vendor) or not _vendor.can_shop(_buyer):
		close_shop()
		return
	_refresh()


func _select(index: int) -> void:
	_selected = index
	for row: Button in _list.get_children():
		row.set_pressed_no_signal(row.get_index() == index)
	if _vendor.has_method("preview_shop_item"):
		var item_id := int(_offers[index].id)
		_vendor.preview_shop_item(item_id)
		_buyer.set_interaction_menu_focus(_vendor.shop_focus(item_id))
	_refresh()


func _buy_selected() -> void:
	if not visible or _buy.disabled:
		return
	_status.text = _vendor.buy_shop_item(_buyer, int(_offers[_selected].id))
	_refresh()


func _refresh() -> void:
	var item := _offers[_selected]
	_cash.text = "Pocket cash   $%d" % _buyer.pocket_cash
	var owned: bool = _vendor.has_method("owns_shop_item") and _vendor.owns_shop_item(_buyer, int(item.id))
	var pending: bool = _vendor.has_method("shop_purchase_pending") and _vendor.shop_purchase_pending()
	var shortfall: int = int(item.price) - _buyer.pocket_cash
	_buy.disabled = owned or pending or shortfall > 0
	_buy.text = "Buy   $%d" % item.price
	if owned:
		_buy.text = "Owned"
	elif pending:
		_buy.text = "In progress"
	elif shortfall > 0:
		_buy.text = "Need $%d more" % shortfall
	if _vendor is ArmsDealerSales:
		_status.text = _vendor.shop_feedback
		_buyer.set_interaction_menu_focus(_vendor.shop_focus(int(item.id)))
	for row: Button in _list.get_children():
		row.disabled = pending
