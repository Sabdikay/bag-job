extends CanvasLayer

const AUIREL := "res://scenes/levels/auirel.tscn"
const TEST_ROOMS := [
	"res://scenes/greybox_test_room.tscn",
	"res://scenes/levels/test_room.tscn",
	"res://scenes/main.tscn",
]

@onready var _master_slider: HSlider = %MasterSlider
@onready var _master_val_label: Label = %MasterValLabel
@onready var _sfx_slider: HSlider = %SfxSlider
@onready var _sfx_val_label: Label = %SfxValLabel
@onready var _key_button: Button = %KeyBindButton
@onready var _hands_option: OptionButton = %HandsOption
@onready var _reset_button: Button = %ResetButton
@onready var _close_button: Button = %CloseButton
@onready var _status_label: Label = %StatusLabel
@onready var _restart_button: Button = %RestartRoundButton
@onready var _restart_hint: Label = %RestartHint
@onready var _restart_dialog: ConfirmationDialog = $RestartConfirmation
@onready var _travel_button: Button = %TravelButton
@onready var _loading_overlay: Control = $LoadingOverlay
@onready var _loading_title: Label = %LoadingTitle
@onready var _loading_progress: ProgressBar = %LoadingProgress

var _is_listening_key: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _return_scene: String = TEST_ROOMS[0]
var _loading: bool = false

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
	_restart_button.pressed.connect(_on_restart_pressed)
	_restart_dialog.confirmed.connect(_on_restart_confirmed)
	_travel_button.pressed.connect(travel_between_levels)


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
	if _loading:
		return
	_previous_mouse_mode = Input.mouse_mode
	visible = true
	_stop_listening_key()
	_refresh_ui()
	_refresh_restart()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_settings() -> void:
	if _loading:
		return
	_restart_dialog.hide()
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
	if not visible or _loading:
		return
	if _restart_dialog.visible:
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


func _process(_delta: float) -> void:
	if visible and not _loading:
		_refresh_restart()


func _refresh_restart() -> void:
	var scene := get_tree().current_scene
	var world := scene as NetworkWorld
	var path := scene.scene_file_path if scene != null else ""
	_travel_button.visible = path == AUIREL or path in TEST_ROOMS
	_travel_button.disabled = not _can_travel_offline()
	_travel_button.text = "Вернуться в Test Room" if path == AUIREL else "Перейти в Auirel"
	_travel_button.tooltip_text = "Переход доступен в локальной игре." if _travel_button.disabled else ""
	_restart_button.disabled = world == null or not world.can_restart_round()
	if world == null or not world.is_round_active():
		_restart_hint.text = "Доступно после начала игры."
	elif not world.multiplayer.is_server():
		_restart_hint.text = "Начать заново для всех может только хост."
	else:
		_restart_hint.text = "Сбросить комнату и игроков. Настройки сохранятся."


func _on_restart_pressed() -> void:
	var world := get_tree().current_scene as NetworkWorld
	if world == null or not world.can_restart_round():
		return
	_stop_listening_key()
	_restart_dialog.dialog_text = "Вернуть деньги, сумки, сейф, оружие и игроков\nв исходное состояние?\n\n" + ("Раунд начнётся заново для всех игроков." if not world.multiplayer.multiplayer_peer is OfflineMultiplayerPeer else "Упаковку денег можно будет пройти ещё раз.")
	_restart_dialog.popup_centered()


func _on_restart_confirmed() -> void:
	var world := get_tree().current_scene as NetworkWorld
	if world != null and world.restart_round():
		close_settings()


func _can_travel_offline() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer == null or peer is OfflineMultiplayerPeer


func travel_between_levels() -> void:
	var tree := get_tree()
	if _loading or tree.current_scene == null or not _can_travel_offline():
		return
	var origin := tree.current_scene.scene_file_path
	if origin != AUIREL and origin not in TEST_ROOMS:
		return
	var destination := _return_scene if origin == AUIREL else AUIREL
	if origin != AUIREL:
		_return_scene = origin
	var request := ResourceLoader.load_threaded_request(destination, "PackedScene")
	if request != OK:
		if not visible:
			open_settings()
		_status_label.text = "Не удалось начать загрузку."
		return
	var was_paused := tree.paused
	tree.paused = true
	_loading = true
	$Backdrop.hide()
	_loading_overlay.show()
	visible = true
	_loading_title.text = "Загрузка Auirel…" if destination == AUIREL else "Загрузка Test Room…"
	_loading_progress.value = 0.0
	await tree.process_frame
	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(destination, progress)
	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not progress.is_empty():
			_loading_progress.value = float(progress[0]) * 100.0
		await tree.process_frame
		status = ResourceLoader.load_threaded_get_status(destination, progress)
	var error := ERR_CANT_OPEN
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_loading_progress.value = 100.0
		var scene := ResourceLoader.load_threaded_get(destination) as PackedScene
		if scene != null:
			var player := tree.current_scene.get_node_or_null("TestPlayer")
			var weapon: PistolWeapon.TravelState
			if player != null:
				weapon = player.call("capture_travel_weapon")
			error = tree.change_scene_to_packed(scene)
			if error == OK:
				await tree.scene_changed
				if destination in TEST_ROOMS and tree.current_scene is NetworkWorld:
					await tree.process_frame
					(tree.current_scene as NetworkWorld).play_offline()
				var arriving_player := tree.current_scene.get_node_or_null("TestPlayer")
				if weapon != null and arriving_player != null:
					arriving_player.call("restore_travel_weapon", weapon, tree.current_scene)
	tree.paused = was_paused
	_loading = false
	_loading_overlay.hide()
	$Backdrop.show()
	if error == OK:
		visible = false
	else:
		_status_label.text = "Не удалось загрузить локацию."
