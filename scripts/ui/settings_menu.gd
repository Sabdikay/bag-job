extends CanvasLayer

const PlayerSettings := preload("res://scripts/game_settings.gd")
const AUIREL := "res://scenes/levels/auirel.tscn"
const SAFEHOUSE := "res://scenes/levels/safehouse.tscn"
const ZOMBIE_NIGHT := "res://scenes/levels/zombie_night.tscn"
const TEST_ROOMS := [
	"res://scenes/greybox_test_room.tscn",
	"res://scenes/levels/test_room.tscn",
	"res://scenes/main.tscn",
]

@onready var _tab_container: TabContainer = %TabContainer
@onready var _master_slider: HSlider = %MasterSlider
@onready var _master_val_label: Label = %MasterValLabel
@onready var _sfx_slider: HSlider = %SfxSlider
@onready var _sfx_val_label: Label = %SfxValLabel
@onready var _music_slider: HSlider = %MusicSlider
@onready var _music_val_label: Label = %MusicValLabel
@onready var _sens_slider: HSlider = %SensSlider
@onready var _sens_val_label: Label = %SensValLabel
@onready var _key_button: Button = %KeyBindButton
@onready var _hands_option: OptionButton = %HandsOption
@onready var _avatar_option: OptionButton = %PlayerAvatarOption
@onready var _reset_button: Button = %ResetButton
@onready var _close_button: Button = %CloseButton
@onready var _status_label: Label = %StatusLabel
@onready var _restart_button: Button = %RestartRoundButton
@onready var _restart_hint: Label = %RestartHint
@onready var _restart_dialog: ConfirmationDialog = $RestartConfirmation
@onready var _travel_button: Button = %TravelButton
@onready var _safehouse_button: Button = %SafehouseButton
@onready var _loading_overlay: Control = $LoadingOverlay
@onready var _loading_title: Label = %LoadingTitle
@onready var _loading_progress: ProgressBar = %LoadingProgress

# Graphics UI
@onready var _preset_option: OptionButton = %PresetOption
@onready var _scale_option: OptionButton = %ScaleOption
@onready var _shadows_option: OptionButton = %ShadowsOption
@onready var _shadow_filter_option: OptionButton = %ShadowFilterOption
@onready var _aa_option: OptionButton = %AntiAliasingOption
@onready var _ssao_check: CheckBox = %SsaoCheck
@onready var _ssil_check: CheckBox = %SsilCheck
@onready var _glow_check: CheckBox = %GlowCheck
@onready var _secondary_shadows_check: CheckBox = %SecondaryShadowsCheck
@onready var _max_fps_option: OptionButton = %MaxFpsOption
@onready var _show_fps_check: CheckBox = %ShowFpsCheck
@onready var _window_mode_option: OptionButton = %WindowModeOption
@onready var _vsync_check: CheckBox = %VsyncCheck

var _session_button: Button
var _zombie_button: Button
var _is_listening_key: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _zombie_return_scene: String = TEST_ROOMS[0]
var _return_scene: String = TEST_ROOMS[0]
var _safehouse_return_scene: String = TEST_ROOMS[0]
var _loading: bool = false
var _suppress_graphics_callbacks: bool = false

var _settings: Node:
	get:
		return get_node_or_null("/root/GameSettings")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_setup_tab_titles()
	_setup_hands_options()
	for spec: PlayerAvatarCatalog.AvatarSpec in PlayerAvatarCatalog.specs():
		_avatar_option.add_item(spec.display_name, spec.id)
	_setup_graphics_options()
	_window_mode_option.clear()
	_window_mode_option.add_item("Оконный", PlayerSettings.WindowMode.WINDOWED)
	_window_mode_option.add_item("Без рамки", PlayerSettings.WindowMode.BORDERLESS)
	_window_mode_option.add_item("Полный экран", PlayerSettings.WindowMode.FULLSCREEN)
	_connect_signals()
	_zombie_button = Button.new()
	_zombie_button.name = "ZombieModeButton"
	_zombie_button.text = "Зомби-режим · Ночь"
	_zombie_button.custom_minimum_size = Vector2(0, 36)
	_travel_button.get_parent().add_child(_zombie_button)
	_travel_button.get_parent().move_child(_zombie_button, _travel_button.get_index() + 1)
	_zombie_button.pressed.connect(open_zombie_mode)
	_session_button = Button.new()
	_session_button.text = "Lobby / Multiplayer"
	_travel_button.get_parent().add_child(_session_button)
	_session_button.pressed.connect(func() -> void:
		var world := get_tree().current_scene as NetworkWorld
		if world != null:
			close_settings()
			world._show_session_menu()
	)
	_refresh_ui()
	if _settings != null:
		_settings.settings_changed.connect(_refresh_ui)


func _setup_tab_titles() -> void:
	if _tab_container != null:
		_tab_container.set_tab_title(0, "🎮 Игра и Звук")
		_tab_container.set_tab_title(1, "🖥 Графика")
		_tab_container.set_tab_title(2, "Персонаж")


func _setup_hands_options() -> void:
	_hands_option.clear()
	_hands_option.add_item("1 фак (Правая рука)", 1)
	_hands_option.add_item("2 фака (Обе руки)", 2)
	_hands_option.add_item("Курить джойнт", 3)
	_hands_option.add_item("Курить сигару", 4)


func _setup_graphics_options() -> void:
	_preset_option.clear()
	_preset_option.add_item("Низкие (Макс. FPS)", 0)
	_preset_option.add_item("Средние (Сбалансированные)", 1)
	_preset_option.add_item("Высокие (Макс. качество)", 2)
	_preset_option.add_item("Пользовательские", 3)

	_scale_option.clear()
	_scale_option.add_item("100% (Нативное)", 100)
	_scale_option.add_item("85% (FSR Качество)", 85)
	_scale_option.add_item("75% (FSR Баланс)", 75)
	_scale_option.add_item("60% (FSR Скорость)", 60)
	_scale_option.add_item("50% (FSR Ультра)", 50)

	_shadows_option.clear()
	_shadows_option.add_item("Выключены (Макс. FPS)", 0)
	_shadows_option.add_item("Низкие (2 каскада, быстрые)", 1)
	_shadows_option.add_item("Средние (4 каскада)", 2)
	_shadows_option.add_item("Высокие", 3)

	_shadow_filter_option.clear()
	_shadow_filter_option.add_item("Резкие края", RenderingServer.SHADOW_QUALITY_HARD)
	_shadow_filter_option.add_item("Минимальное", RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	_shadow_filter_option.add_item("Низкое", RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	_shadow_filter_option.add_item("Среднее", RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	_shadow_filter_option.add_item("Высокое", RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	_shadow_filter_option.add_item("Ультра", RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)

	_aa_option.clear()
	_aa_option.add_item("Выключено", 0)
	_aa_option.add_item("FXAA (Быстрое)", 1)
	_aa_option.add_item("MSAA 2x (Геометрия)", 2)
	_aa_option.add_item("MSAA 2x + FXAA", 3)
	_aa_option.add_item("TAA (Без шума и сетки)", 4)
	_aa_option.add_item("TAA + FXAA (Максимальное)", 5)

	_max_fps_option.clear()
	_max_fps_option.add_item("30 FPS", 30)
	_max_fps_option.add_item("60 FPS", 60)
	_max_fps_option.add_item("120 FPS", 120)
	_max_fps_option.add_item("144 FPS", 144)
	_max_fps_option.add_item("Без лимита", 0)


func _connect_signals() -> void:
	_master_slider.value_changed.connect(_on_master_slider_changed)
	_sfx_slider.value_changed.connect(_on_sfx_slider_changed)
	_music_slider.value_changed.connect(_on_music_slider_changed)
	_sens_slider.value_changed.connect(_on_sens_slider_changed)
	_key_button.pressed.connect(_start_listening_key)
	_hands_option.item_selected.connect(_on_hands_selected)
	_avatar_option.item_selected.connect(func(index: int) -> void:
		_settings.select_player_avatar(_avatar_option.get_item_id(index)))
	_reset_button.pressed.connect(_on_reset_pressed)
	_close_button.pressed.connect(close_settings)
	_restart_button.pressed.connect(_on_restart_pressed)
	_restart_dialog.confirmed.connect(_on_restart_confirmed)
	_travel_button.pressed.connect(travel_between_levels)
	_safehouse_button.pressed.connect(_enter_safehouse)

	# Graphics signals
	_preset_option.item_selected.connect(_on_preset_selected)
	_scale_option.item_selected.connect(_on_scale_selected)
	_shadows_option.item_selected.connect(_on_shadows_selected)
	_shadow_filter_option.item_selected.connect(_on_shadow_filter_selected)
	_aa_option.item_selected.connect(_on_aa_selected)
	_ssao_check.toggled.connect(_on_ssao_toggled)
	_ssil_check.toggled.connect(_on_ssil_toggled)
	_glow_check.toggled.connect(_on_glow_toggled)
	_secondary_shadows_check.toggled.connect(_on_secondary_shadows_toggled)
	_max_fps_option.item_selected.connect(_on_max_fps_selected)
	_show_fps_check.toggled.connect(_on_show_fps_toggled)
	_window_mode_option.item_selected.connect(_on_window_mode_selected)
	_vsync_check.toggled.connect(_on_vsync_toggled)


func _refresh_ui() -> void:
	if _settings == null:
		return

	_suppress_graphics_callbacks = true

	# Audio & Controls
	var master_pct := int(round(_settings.master_volume * 100.0))
	_master_slider.set_value_no_signal(master_pct)
	_master_val_label.text = "%d%%" % master_pct

	var sfx_pct := int(round(_settings.sfx_volume * 100.0))
	_sfx_slider.set_value_no_signal(sfx_pct)
	_sfx_val_label.text = "%d%%" % sfx_pct

	var music_pct := int(round(_settings.music_volume * 100.0))
	_music_slider.set_value_no_signal(music_pct)
	_music_val_label.text = "%d%%" % music_pct

	var sens_mult := float(_settings.mouse_sensitivity) / PlayerSettings.DEFAULT_MOUSE_SENSITIVITY
	_sens_slider.set_value_no_signal(sens_mult)
	_sens_val_label.text = "%.2f×" % sens_mult

	_key_button.text = "[ %s ]" % _settings.get_taunt_key_name()
	var hand_idx := _hands_option.get_item_index(_settings.taunt_hands)
	if hand_idx >= 0:
		_hands_option.selected = hand_idx
	_avatar_option.select(_avatar_option.get_item_index(_settings.player_avatar))

	# Graphics UI
	var preset_idx := _preset_option.get_item_index(_settings.graphics_preset)
	if preset_idx >= 0:
		_preset_option.selected = preset_idx

	var scale_pct := int(round(_settings.render_scale * 100.0))
	var scale_idx := _scale_option.get_item_index(scale_pct)
	if scale_idx >= 0:
		_scale_option.selected = scale_idx
	else:
		# Nearest match
		if scale_pct >= 95:
			_scale_option.selected = _scale_option.get_item_index(100)
		elif scale_pct >= 80:
			_scale_option.selected = _scale_option.get_item_index(85)
		elif scale_pct >= 70:
			_scale_option.selected = _scale_option.get_item_index(75)
		elif scale_pct >= 55:
			_scale_option.selected = _scale_option.get_item_index(60)
		else:
			_scale_option.selected = _scale_option.get_item_index(50)

	var shadow_idx := _shadows_option.get_item_index(_settings.shadow_quality)
	if shadow_idx >= 0:
		_shadows_option.selected = shadow_idx

	_shadow_filter_option.select(_shadow_filter_option.get_item_index(_settings.shadow_filter_quality))
	_shadow_filter_option.disabled = _settings.shadow_quality == 0

	var aa_idx := _aa_option.get_item_index(_settings.anti_aliasing)
	if aa_idx >= 0:
		_aa_option.selected = aa_idx

	_ssao_check.set_pressed_no_signal(_settings.ssao_enabled)
	_ssil_check.set_pressed_no_signal(_settings.ssil_enabled)
	_glow_check.set_pressed_no_signal(_settings.glow_enabled)
	_secondary_shadows_check.set_pressed_no_signal(_settings.secondary_shadows_enabled)

	var fps_idx := _max_fps_option.get_item_index(_settings.max_fps)
	if fps_idx >= 0:
		_max_fps_option.selected = fps_idx
	else:
		_max_fps_option.selected = _max_fps_option.get_item_index(0)

	_show_fps_check.set_pressed_no_signal(_settings.show_fps)
	var win_idx := _window_mode_option.get_item_index(_settings.window_mode)
	if win_idx >= 0:
		_window_mode_option.selected = win_idx
	_vsync_check.set_pressed_no_signal(_settings.vsync_enabled)

	_suppress_graphics_callbacks = false

	if not _is_listening_key:
		_status_label.text = "Настройки сохраняются автоматически."


func _on_preset_selected(index: int) -> void:
	if _suppress_graphics_callbacks or _settings == null:
		return
	var preset_id := _preset_option.get_item_id(index)
	_settings.apply_preset(preset_id)


func _on_scale_selected(index: int) -> void:
	if _suppress_graphics_callbacks or _settings == null:
		return
	var pct := _scale_option.get_item_id(index)
	var scale_val := float(pct) / 100.0
	_settings.set_render_scale(scale_val)


func _on_shadows_selected(index: int) -> void:
	if _suppress_graphics_callbacks or _settings == null:
		return
	var quality := _shadows_option.get_item_id(index)
	_settings.set_shadow_quality(quality)


func _on_shadow_filter_selected(index: int) -> void:
	if _suppress_graphics_callbacks or _settings == null:
		return
	_settings.set_shadow_filter_quality(_shadow_filter_option.get_item_id(index))


func _on_aa_selected(index: int) -> void:
	if _suppress_graphics_callbacks or _settings == null:
		return
	var aa_mode := _aa_option.get_item_id(index)
	_settings.set_anti_aliasing(aa_mode)


func _on_ssao_toggled(pressed: bool) -> void:
	if _suppress_graphics_callbacks or _settings == null:
		return
	_settings.set_ssao_enabled(pressed)


func _on_ssil_toggled(pressed: bool) -> void:
	if _suppress_graphics_callbacks or _settings == null:
		return
	_settings.set_ssil_enabled(pressed)


func _on_glow_toggled(pressed: bool) -> void:
	if _suppress_graphics_callbacks or _settings == null:
		return
	_settings.set_glow_enabled(pressed)


func _on_secondary_shadows_toggled(pressed: bool) -> void:
	if _suppress_graphics_callbacks or _settings == null:
		return
	_settings.set_secondary_shadows_enabled(pressed)


func _on_max_fps_selected(index: int) -> void:
	if _suppress_graphics_callbacks or _settings == null:
		return
	var fps := _max_fps_option.get_item_id(index)
	_settings.set_max_fps(fps)


func _on_show_fps_toggled(pressed: bool) -> void:
	if _suppress_graphics_callbacks or _settings == null:
		return
	_settings.set_show_fps(pressed)


func _on_window_mode_selected(index: int) -> void:
	if _suppress_graphics_callbacks or _settings == null:
		return
	_settings.set_window_mode(_window_mode_option.get_item_id(index))


func _on_vsync_toggled(pressed: bool) -> void:
	if _suppress_graphics_callbacks or _settings == null:
		return
	_settings.set_vsync_enabled(pressed)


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


func _on_music_slider_changed(value: float) -> void:
	var pct := int(value)
	_music_val_label.text = "%d%%" % pct
	if _settings != null:
		_settings.set_music_volume(value / 100.0)


func _on_sens_slider_changed(value: float) -> void:
	_sens_val_label.text = "%.2f×" % value
	if _settings != null:
		_settings.set_mouse_sensitivity(value * PlayerSettings.DEFAULT_MOUSE_SENSITIVITY)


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
	var connection_menu := get_tree().root.find_child("ConnectionMenu", true, false)
	var in_menu: bool = connection_menu != null and connection_menu.visible
	if not in_menu:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = _previous_mouse_mode as Input.MouseMode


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
			_stop_listening_key()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and not event.is_echo():
		close_settings()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible and not _loading:
		_session_button.visible = get_tree().current_scene is NetworkWorld
		_refresh_restart()


func _refresh_restart() -> void:
	var scene := get_tree().current_scene
	var world := scene as NetworkWorld
	var path := scene.scene_file_path if scene != null else ""
	var in_test_room := path in TEST_ROOMS
	var can_travel := _can_travel_offline()
	var travel_hint := "" if can_travel else "Переход доступен в локальной игре."
	_safehouse_button.visible = in_test_room
	_safehouse_button.disabled = not can_travel
	_safehouse_button.tooltip_text = travel_hint
	_travel_button.visible = path in [AUIREL, SAFEHOUSE, ZOMBIE_NIGHT] or in_test_room
	_travel_button.disabled = not can_travel
	_travel_button.text = "Перейти в Auirel"
	if path in [SAFEHOUSE, ZOMBIE_NIGHT]:
		_travel_button.text = "Вернуться в Test Room"
	elif path == AUIREL:
		_travel_button.text = "Вернуться в Safehouse" if _return_scene == SAFEHOUSE else "Вернуться в Test Room"
	_travel_button.tooltip_text = travel_hint
	if _zombie_button != null:
		_zombie_button.visible = path != ZOMBIE_NIGHT and (path == AUIREL or path in TEST_ROOMS)
		_zombie_button.disabled = _travel_button.disabled
	var auirel_round := _can_restart_auirel(scene)
	var zombie_round := _can_restart_zombie(scene)
	var standalone := auirel_round or zombie_round
	_restart_button.disabled = not standalone and (world == null or not world.can_restart_round())
	if zombie_round:
		_restart_hint.text = "Начать Зомби-режим заново. Настройки сохранятся."
	elif auirel_round:
		_restart_hint.text = "Начать новую прогулку по Auirel. Настройки сохранятся."
	elif world == null or not world.is_round_active():
		_restart_hint.text = "Доступно после начала игры."
	elif not world.multiplayer.is_server():
		_restart_hint.text = "Начать заново для всех может только хост."
	else:
		_restart_hint.text = "Сбросить комнату и игроков. Настройки сохранятся."


func _on_restart_pressed() -> void:
	if _loading:
		return
	var scene := get_tree().current_scene
	if _can_restart_zombie(scene):
		_stop_listening_key()
		_restart_dialog.dialog_text = "Начать Зомби-режим заново?\nВолны, деньги, оружие и баррикады сбросятся."
		_restart_dialog.popup_centered()
		return
	if _can_restart_auirel(scene):
		_stop_listening_key()
		_restart_dialog.dialog_text = "Начать раунд в Auirel заново?\nДеньги, предметы и персонажи вернутся в исходное состояние."
		_restart_dialog.popup_centered()
		return
	var world := scene as NetworkWorld
	if world == null or not world.can_restart_round():
		return
	_stop_listening_key()
	_restart_dialog.dialog_text = "Вернуть деньги, сумки, сейф, оружие и игроков\nв исходное состояние?\n\n" + ("Раунд начнётся заново для всех игроков." if not world.multiplayer.multiplayer_peer is OfflineMultiplayerPeer else "Упаковку денег можно будет пройти ещё раз.")
	_restart_dialog.popup_centered()


func _on_restart_confirmed() -> void:
	if _loading:
		return
	var scene := get_tree().current_scene
	if _can_restart_zombie(scene):
		_restart_dialog.hide()
		_load_offline_level(ZOMBIE_NIGHT, true)
		return
	if _can_restart_auirel(scene):
		_restart_dialog.hide()
		_load_offline_level(AUIREL, true)
		return
	var world := scene as NetworkWorld
	if world != null and world.restart_round():
		close_settings()


func _can_restart_auirel(scene: Node) -> bool:
	return scene != null and scene.scene_file_path == AUIREL and _can_travel_offline()


func _can_restart_zombie(scene: Node) -> bool:
	return scene != null and scene.scene_file_path == ZOMBIE_NIGHT and _can_travel_offline()


func _can_travel_offline() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer == null or peer is OfflineMultiplayerPeer


func travel_between_levels() -> void:
	var tree := get_tree()
	if _loading or tree.current_scene == null or not _can_travel_offline():
		return
	var origin := tree.current_scene.scene_file_path
	if origin == SAFEHOUSE:
		_load_offline_level(_safehouse_return_scene)
		return
	if origin != AUIREL and origin != ZOMBIE_NIGHT and origin not in TEST_ROOMS:
		return
	if origin == ZOMBIE_NIGHT:
		_load_offline_level(_zombie_return_scene)
		return
	var destination := _return_scene if origin == AUIREL else AUIREL
	if origin != AUIREL:
		_return_scene = origin
	_load_offline_level(destination)


func _enter_safehouse() -> void:
	var scene := get_tree().current_scene
	if _loading or scene == null or scene.scene_file_path not in TEST_ROOMS or not _can_travel_offline():
		return
	_safehouse_return_scene = scene.scene_file_path
	_load_offline_level(SAFEHOUSE)


func depart_safehouse() -> void:
	var scene := get_tree().current_scene
	if _loading or scene == null or scene.scene_file_path != SAFEHOUSE or not _can_travel_offline():
		return
	_return_scene = SAFEHOUSE
	_load_offline_level(AUIREL)


func open_zombie_mode() -> void:
	var tree := get_tree()
	if _loading or tree.current_scene == null or not _can_travel_offline():
		return
	var origin := tree.current_scene.scene_file_path
	if origin in TEST_ROOMS:
		_zombie_return_scene = origin
	_load_offline_level(ZOMBIE_NIGHT)


func _load_offline_level(destination: String, restart: bool = false) -> void:
	var tree := get_tree()
	var scene_progress := 90.0 if destination == AUIREL else 100.0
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
	if restart:
		_loading_title.text = "Перезапуск Зомби-режима…" if destination == ZOMBIE_NIGHT else "Перезапуск Auirel…"
	elif destination == SAFEHOUSE:
		_loading_title.text = "Загрузка Safehouse…"
	else:
		_loading_title.text = "Запуск Зомби-режима…" if destination == ZOMBIE_NIGHT else ("Загрузка Auirel…" if destination == AUIREL else "Загрузка Test Room…")
	_loading_progress.value = 0.0
	await tree.process_frame
	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(destination, progress)
	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not progress.is_empty():
			_loading_progress.value = float(progress[0]) * scene_progress
		await tree.process_frame
		status = ResourceLoader.load_threaded_get_status(destination, progress)
	var error := ERR_CANT_OPEN
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_loading_progress.value = scene_progress
		var scene := ResourceLoader.load_threaded_get(destination) as PackedScene
		if scene != null:
			var origin := tree.current_scene.scene_file_path if tree.current_scene != null else ""
			var carry_inventory := not restart and destination != ZOMBIE_NIGHT and origin != ZOMBIE_NIGHT
			var inventory: Dictionary = {}
			if carry_inventory:
				var player := tree.current_scene.get_node_or_null("TestPlayer")
				if player != null:
					inventory = player.call("capture_travel_inventory")
			error = tree.change_scene_to_packed(scene)
			if error == OK:
				await tree.scene_changed
				var arriving_level := tree.current_scene
				if destination in TEST_ROOMS and arriving_level is NetworkWorld:
					await tree.process_frame
					(arriving_level as NetworkWorld).play_offline()
				if carry_inventory:
					var arriving_player := arriving_level.get_node_or_null("TestPlayer")
					if arriving_player != null:
						arriving_player.call("restore_travel_inventory", inventory, arriving_level)
				if destination == AUIREL:
					_loading_title.text = "Подготовка персонажей…"
					var population := arriving_level.get_node("Population")
					if not population.ready_to_live:
						await population.population_ready
					await tree.process_frame
				_loading_progress.value = 100.0
	tree.paused = was_paused
	_loading = false
	_loading_overlay.hide()
	$Backdrop.show()
	if error == OK:
		visible = false
	else:
		_status_label.text = "Не удалось перезапустить Auirel." if restart else "Не удалось загрузить локацию."
