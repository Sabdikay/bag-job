extends CanvasLayer

@onready var _panel: PanelContainer = %SettingsPanel
@onready var _master_slider: HSlider = %MasterSlider
@onready var _master_val_label: Label = %MasterValLabel
@onready var _sfx_slider: HSlider = %SfxSlider
@onready var _sfx_val_label: Label = %SfxValLabel
@onready var _key_button: Button = %KeyBindButton
@onready var _hands_option: OptionButton = %HandsOption
@onready var _reset_button: Button = %ResetButton
@onready var _close_button: Button = %CloseButton
@onready var _status_label: Label = %StatusLabel

var _is_listening_key: bool = false
var _previous_mouse_mode: int = Input.MOUSE_MODE_VISIBLE

var _settings: Node:
	get:
		return get_node_or_null("/root/GameSettings")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_setup_hands_options()
	_connect_signals()
	_refresh_ui()
	if _settings != null:
		_settings.settings_changed.connect(_refresh_ui)


func _setup_hands_options() -> void:
	_hands_option.clear()
	_hands_option.add_item("1 фак (Правая рука)", 1)
	_hands_option.add_item("2 фака (Обе руки)", 2)


func _connect_signals() -> void:
	_master_slider.value_changed.connect(_on_master_slider_changed)
	_sfx_slider.value_changed.connect(_on_sfx_slider_changed)
	_key_button.pressed.connect(_start_listening_key)
	_hands_option.item_selected.connect(_on_hands_selected)
	_reset_button.pressed.connect(_on_reset_pressed)
	_close_button.pressed.connect(close_settings)


func _refresh_ui() -> void:
	if _settings == null:
		return

	var master_pct := int(round(_settings.master_volume * 100.0))
	_master_slider.set_value_no_signal(master_pct)
	_master_val_label.text = "%d%%" % master_pct

	var sfx_pct := int(round(_settings.sfx_volume * 100.0))
	_sfx_slider.set_value_no_signal(sfx_pct)
	_sfx_val_label.text = "%d%%" % sfx_pct

	_key_button.text = "[ %s ]" % _settings.get_taunt_key_name()
	var hand_idx := _hands_option.get_item_index(_settings.taunt_hands)
	if hand_idx >= 0:
		_hands_option.selected = hand_idx
	if not _is_listening_key:
		_status_label.text = "Настройки сохраняются автоматически."


func _on_master_slider_changed(value: float) -> void:
	var pct := int(value)
	_master_val_label.text = "%d%%" % pct
	if _settings != null:
		_settings.set_master_volume(value / 100.0)


func _on_sfx_slider_changed(value: float) -> void:
	var pct := int(value)
	_sfx_val_label.text = "%d%%" % pct
	if _settings != null:
		_settings.set_sfx_volume(value / 100.0)


func _start_listening_key() -> void:
	_is_listening_key = true
	_key_button.text = "[ Нажмите любую клавишу... ]"
	_status_label.text = "Нажмите желаемую клавишу на клавиатуре (или ESC для отмены)."


func _stop_listening_key() -> void:
	_is_listening_key = false
	_refresh_ui()


func _on_hands_selected(index: int) -> void:
	var hand_id := _hands_option.get_item_id(index)
	if _settings != null:
		_settings.set_taunt_hands(hand_id)


func _on_reset_pressed() -> void:
	_stop_listening_key()
	if _settings != null:
		_settings.reset_to_defaults()


func open_settings() -> void:
	_previous_mouse_mode = Input.mouse_mode
	visible = true
	_stop_listening_key()
	_refresh_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_settings() -> void:
	visible = false
	_stop_listening_key()
	# If in active gameplay and connection menu is not open, return to captured mouse
	var connection_menu := get_tree().root.find_child("ConnectionMenu", true, false)
	var in_menu: bool = connection_menu != null and connection_menu.visible
	if not in_menu:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = _previous_mouse_mode


func toggle_settings() -> void:
	if visible:
		close_settings()
	else:
		open_settings()


func _input(event: InputEvent) -> void:
	if not visible:
		return

	if _is_listening_key:
		if event is InputEventKey and event.pressed and not event.echo:
			var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
			if key == KEY_ESCAPE:
				_stop_listening_key()
			else:
				if _settings != null:
					_settings.set_taunt_key(key)
				_stop_listening_key()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed:
			# Click outside button cancels key waiting
			_stop_listening_key()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and not event.is_echo():
		close_settings()
		get_viewport().set_input_as_handled()
