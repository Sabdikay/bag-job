extends CanvasLayer

const BRASS := Color("#f0bf78")
const TEXT := Color("#f5e8d7")
const MUTED := Color("#c9b7a5")
const WIN := Color("#9fe4b6")

var _machine: SlotMachine
var _actor: CharacterBody3D
var _mouse_mode: Input.MouseMode
var _amount: LineEdit
var _wallet: Label
var _status: Label
var _max: Button
var _spin: Button
var _pending: bool = false


func _ready() -> void:
	layer = 15
	hide()
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.031, 0.025, 0.028, 0.12)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 304
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override("panel", _style(Color("#201b20"), Color("#785943"), 12, 18))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	panel.offset_left = -328
	panel.offset_right = -24
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)

	var header := HBoxContainer.new()
	content.add_child(header)
	var heading := _label("Lucky Sevens", 25, TEXT)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var close := Button.new()
	close.text = "×"
	close.tooltip_text = "Close (Esc)"
	close.custom_minimum_size = Vector2(34, 32)
	close.pressed.connect(close_menu)
	header.add_child(close)
	_wallet = _label("", 15, BRASS)
	content.add_child(_wallet)
	content.add_child(HSeparator.new())
	content.add_child(_label("Wager", 14, MUTED))
	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 7)
	content.add_child(input_row)
	_amount = LineEdit.new()
	_amount.custom_minimum_size.y = 39
	_amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_amount.placeholder_text = "Whole dollars"
	_amount.max_length = 15
	_amount.add_theme_stylebox_override("normal", _style(Color("#151317"), Color("#725845"), 6, 8))
	_amount.text_submitted.connect(func(_value: String) -> void: _request_spin())
	input_row.add_child(_amount)
	_max = Button.new()
	_max.text = "Max"
	_max.custom_minimum_size.x = 56
	_max.pressed.connect(func() -> void: _amount.text = str(_actor.pocket_cash))
	input_row.add_child(_max)
	_spin = Button.new()
	_spin.text = "Spin"
	_spin.custom_minimum_size.y = 40
	_spin.add_theme_stylebox_override("normal", _style(Color("#e2a358"), Color("#fac882"), 6, 5))
	_spin.add_theme_stylebox_override("hover", _style(Color("#f0ba73"), Color("#ffde99"), 6, 5))
	_spin.add_theme_stylebox_override("pressed", _style(Color("#bf833e"), Color("#edaf66"), 6, 5))
	_spin.add_theme_color_override("font_color", Color("#291d1a"))
	_spin.add_theme_color_override("font_hover_color", Color("#291d1a"))
	_spin.add_theme_color_override("font_pressed_color", Color("#291d1a"))
	_spin.pressed.connect(_request_spin)
	content.add_child(_spin)
	_status = _label("", 14, MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 19.0
	content.add_child(_status)
	content.add_child(HSeparator.new())
	content.add_child(_label("Payouts · center line", 15, TEXT))
	for symbol: int in range(SlotMachine.Symbol.SEVEN, SlotMachine.Symbol.LEMON - 1, -1):
		var name_ := "7  7  7" if symbol == SlotMachine.Symbol.SEVEN else "3 " + SlotMachine.SYMBOL_NAMES[symbol]
		_add_payout(content, name_, SlotMachine.TRIPLE_PAYOUTS[symbol])
	_add_payout(content, "Any pair", 1)


func open_for(actor: CharacterBody3D, machine: SlotMachine) -> void:
	if visible or not machine.can_reach(actor):
		return
	_machine = machine
	_actor = actor
	_pending = false
	_amount.text = "1" if actor.pocket_cash > 0 else ""
	_status.text = "" if actor.pocket_cash > 0 else "Collect loose cash in the showroom."
	_status.modulate = Color.WHITE
	_machine.wager_resolved.connect(_on_wager_resolved)
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	actor.set_interaction_menu_open(true)
	actor.set_interaction_menu_focus(machine.focus_point())
	show()
	_refresh()
	_amount.grab_focus()
	_amount.select_all()


func close_menu() -> void:
	if not visible:
		return
	hide()
	if is_instance_valid(_machine):
		_machine.wager_resolved.disconnect(_on_wager_resolved)
	if is_instance_valid(_actor):
		_actor.set_interaction_menu_open(false)
	_machine = null
	_actor = null
	Input.mouse_mode = _mouse_mode


func _exit_tree() -> void:
	if visible:
		Input.mouse_mode = _mouse_mode


func _input(event: InputEvent) -> void:
	if visible and not event.is_echo() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact")):
		get_viewport().set_input_as_handled()
		close_menu()


func _process(_delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(_machine) or not _machine.is_inside_tree() or not _machine.can_reach(_actor):
		close_menu()
		return
	_refresh()


func _read_wager() -> int:
	return _amount.text.to_int() if _amount.text.is_valid_int() else 0


func _refresh() -> void:
	var wager := _read_wager()
	_wallet.text = "Pocket cash   $%d" % _actor.pocket_cash
	var locked := _pending or _machine.busy
	_spin.disabled = locked or wager <= 0 or wager > _actor.pocket_cash
	_spin.text = "Spinning…" if locked else "Spin"
	_amount.editable = not locked
	_max.disabled = locked or _actor.pocket_cash == 0


func _request_spin() -> void:
	if not visible or _pending or _machine.busy:
		return
	var wager := _read_wager()
	if wager <= 0 or wager > _actor.pocket_cash:
		_status.text = "Enter a wager within your pocket cash."
		_status.modulate = Color.WHITE
		return
	_pending = true
	_status.text = "Wagered $%d" % wager
	_status.modulate = Color.WHITE
	_machine.request_spin(wager)
	_refresh()


func _on_wager_resolved(message: String, wager: int, payout: int) -> void:
	_pending = false
	_status.modulate = Color.WHITE
	if not message.is_empty():
		_status.text = message
	elif payout == 0:
		_status.text = "No match  ·  −$%d" % wager
	elif payout == wager:
		_status.text = "Pair  ·  $%d returned" % payout
	else:
		_status.text = "Paid $%d  ·  +$%d profit" % [payout, payout - wager]
		_status.modulate = WIN


func _add_payout(parent: VBoxContainer, name_: String, multiple: int) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var item := _label(name_, 14, MUTED)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(item)
	row.add_child(_label("×%d" % multiple, 14, BRASS))


func _label(value: String, size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = value
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	return node


func _style(fill: Color, border: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	return style
