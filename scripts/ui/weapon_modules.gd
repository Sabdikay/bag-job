class_name WeaponModulesMenu
extends CanvasLayer

signal module_selected(flag: int, enabled: bool)

const ACCENT := Color("#ffc67c")
const TEXT := Color("#e7ebe9")
const MUTED := Color("#9caeae")
const TILE_SIZE := 64.0
const OPEN_REFLEX_DESCRIPTION := "Открытый коллиматор с красной точкой. Увеличение 1×."
const MODULE_DESCRIPTIONS := {
	HK416Model.Module.SUPPRESSOR: "Приглушает выстрел и убирает вспышку. Радиус слышимости для NPC −60%.",
	HK416Model.Module.MUZZLE_BRAKE: "−20% ко всей отдаче. Выстрел громче, вспышка ярче.",
	HK416Model.Module.COMPENSATOR: "−30% вертикальной отдачи.",
	HK416Model.Module.FLASH_HIDER: "Убирает дульную вспышку. −10% ко всей отдаче.",
	HK416Model.Module.ACOG: "Увеличение 4× внутри линзы.",
	HK416Model.Module.SCOPE_2X: "Увеличение 2× внутри линзы.",
	HK416Model.Module.FOREGRIP: "−30% вертикальной отдачи.",
	HK416Model.Module.ANGLED_GRIP: "−20% горизонтальной отдачи.",
	HK416Model.Module.HAND_STOP: "−20% времени входа в прицел.",
	HK416Model.Module.EXTENDED_MAGAZINE: "Вмещает 40 патронов. Нажмите R после установки, чтобы пополнить магазин.",
	HK416Model.Module.LASER: "Зелёный луч заканчивается точкой на поверхности перед оружием.",
	HK416Model.Module.FLASHLIGHT: "Освещает пространство перед оружием, пока установлен.",
	Remington870Model.MOE_FORE_END: "−10% времени помпового цикла после выстрела.",
	Remington870Model.SHELL_CARRIER: "−15% времени поштучной зарядки.",
	AA12Model.GRAPHITE_FINISH: "Графитовая отделка корпуса.",
}
const RIFLE_SLOTS := [
	{"name": &"Muzzle", "label": "Дульная насадка", "screen": Vector2(0.47, 0.16),
			"choices": {"Штатная": 0, "Глушитель": HK416Model.Module.SUPPRESSOR, "Дульный тормоз": HK416Model.Module.MUZZLE_BRAKE,
					"Компенсатор": HK416Model.Module.COMPENSATOR, "Пламегаситель": HK416Model.Module.FLASH_HIDER}},
	{"name": &"Optic", "label": "Прицел", "screen": Vector2(0.76, 0.27),
			"key": "1", "choices": {"Механический": 0, "Голографический": HK416Model.Module.HOLOGRAPHIC, "Коллиматор": HK416Model.Module.REFLEX,
					"ACOG": HK416Model.Module.ACOG, "2x прицел": HK416Model.Module.SCOPE_2X}},
	{"name": &"Side", "label": "Боковое крепление", "screen": Vector2(0.33, 0.44),
			"choices": {"Без модуля": 0, "Фонарь": HK416Model.Module.FLASHLIGHT, "Лазер": HK416Model.Module.LASER}},
	{"name": &"Grip", "label": "Рукоятка", "screen": Vector2(0.38, 0.67),
			"key": "2", "choices": {"Без рукоятки": 0, "Вертикальная": HK416Model.Module.FOREGRIP,
					"Угловая": HK416Model.Module.ANGLED_GRIP, "Упор": HK416Model.Module.HAND_STOP}},
	{"name": &"Magazine", "label": "Магазин", "screen": Vector2(0.56, 0.81),
			"choices": {"Штатный": 0, "Увеличенный (40)": HK416Model.Module.EXTENDED_MAGAZINE}},
]
const SIDEARM_SLOTS := [
	{"name": &"Muzzle", "label": "Дульная насадка", "screen": Vector2(0.43, 0.23),
			"choices": {"Штатная": 0, "Глушитель": HK416Model.Module.SUPPRESSOR}},
	{"name": &"Optic", "label": "Прицел", "screen": Vector2(0.71, 0.27),
			"choices": {"Механический": 0, "Коллиматор": HK416Model.Module.REFLEX}},
	{"name": &"Side", "label": "Подствольный модуль", "screen": Vector2(0.35, 0.61),
			"choices": {"Без модуля": 0, "Фонарь": HK416Model.Module.FLASHLIGHT, "Лазер": HK416Model.Module.LASER}},
	{"name": &"Magazine", "label": "Магазин", "screen": Vector2(0.73, 0.7),
			"choices": {"Штатный": 0, "Увеличенный": HK416Model.Module.EXTENDED_MAGAZINE}},
]
const SHOTGUN_SLOTS := [
	{"name": &"ForeEnd", "label": "Цевьё", "screen": Vector2(0.76, 0.64),
			"choices": {"Штатное": 0, "MOE 870": Remington870Model.MOE_FORE_END}},
	{"name": &"Optic", "label": "Прицел", "screen": Vector2(0.70, 0.24),
			"choices": {"Механический": 0, "Коллиматор": HK416Model.Module.REFLEX}},
	{"name": &"Carrier", "label": "Держатель патронов", "screen": Vector2(0.35, 0.58),
			"choices": {"Без держателя": 0, "Боковой держатель": Remington870Model.SHELL_CARRIER}},
]
const AA12_SLOTS := [
	{"name": &"Finish", "label": "Отделка корпуса", "screen": Vector2(0.70, 0.47),
		"choices": {"Штатная": 0, "Графит": AA12Model.GRAPHITE_FINISH}},
]

@onready var _overlay: Control = $Overlay
@onready var _weapon_name: Label = $Overlay/WeaponName
@onready var _title: Label = $Overlay/Title
@onready var _close_button: Button = $Overlay/Close
@onready var _picker: PanelContainer = $Overlay/Picker
@onready var _picker_title: Label = $Overlay/Picker/Content/Title
@onready var _options: VBoxContainer = $Overlay/Picker/Content/Options
@onready var _description: Label = $Overlay/Picker/Content/Description

var _buttons: Array[Button] = []
var _slots: Array = []
var _slot_masks: Array[int] = []
var _slots_by_flag: Dictionary[int, int] = {}
var _selected_slot := -1
var _display_mask := 0
var _camera: Camera3D
var weapon: PistolWeapon
var _rifle: HK416Weapon
var _mount_frame: Node3D
var _mounts: Dictionary[StringName, Vector3] = {}
var _available_modules: int
var _hidden_hud: CanvasLayer
var _synced_mask := -1


func _ready() -> void:
	_overlay.draw.connect(_draw_overlay)
	_overlay.resized.connect(_layout_slots)
	_close_button.pressed.connect(close)
	set_process(false)


func _build_slots() -> void:
	for button: Button in _buttons:
		_overlay.remove_child(button)
		button.queue_free()
	_buttons.clear()
	_slot_masks.clear()
	_slots_by_flag.clear()
	for index in _slots.size():
		var slot: Dictionary = _slots[index]
		var button := Button.new()
		button.name = slot.name
		button.visible = _mounts.has(slot.name)
		button.toggle_mode = true
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.accessibility_name = slot.label
		button.draw.connect(_draw_icon.bind(button))
		button.pressed.connect(_toggle_picker.bind(index))
		_overlay.add_child(button)
		_buttons.append(button)
		_add_caption(button, "Title", slot.label, 69.0, 15, TEXT)
		_add_caption(button, "Status", "", 89.0, 12, MUTED)
		var slot_mask := 0
		for flag: int in slot.choices.values():
			if flag > 0:
				slot_mask |= flag
				_slots_by_flag[flag] = index
		_slot_masks.append(slot_mask)
	_overlay.move_child(_picker, -1)
	_layout_slots()


func _add_caption(button: Button, caption_name: String, caption: String, y: float, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.name = caption_name
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	button.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.offset_left = -81.0
	label.offset_right = 81.0
	label.offset_top = y
	label.offset_bottom = y + 19.0


func _layout_slots() -> void:
	var layout_width := minf(_overlay.size.x, _overlay.size.y * 16.0 / 9.0)
	var layout_size := Vector2(layout_width, _overlay.size.y)
	var layout_origin := Vector2((_overlay.size.x - layout_width) * 0.5, 0.0)
	_picker.position.x = layout_origin.x + 46.0
	for index in _buttons.size():
		var slot: Dictionary = _slots[index]
		var button := _buttons[index]
		button.size = Vector2.ONE * TILE_SIZE
		button.position = (layout_origin + layout_size * Vector2(slot.screen) - button.size * 0.5).round()
	_overlay.queue_redraw()


func open(equipped: PistolWeapon, camera: Camera3D, hud: CanvasLayer) -> void:
	weapon = equipped
	_rifle = equipped as HK416Weapon
	_weapon_name.text = equipped.display_name
	_camera = camera
	_available_modules = equipped.get_available_modules()
	if _rifle != null:
		_mount_frame = _rifle.model
		_mounts = _rifle.model.inspection_mounts
		_slots = RIFLE_SLOTS.filter(func(slot: Dictionary) -> bool: return _mounts.has(slot.name))
	elif equipped is SMGWeapon:
		_slots = []
		_mount_frame = equipped.model
		_mounts = {}
		for marker: Marker3D in _mount_frame.get_node(^"AccessoryMounts").get_children():
			_mounts[marker.name] = marker.position
		for slot: Dictionary in RIFLE_SLOTS:
			if not _mounts.has(slot.name):
				continue
			var choices := {}
			for label: String in slot.choices:
				var flag: int = slot.choices[label]
				if flag == 0 or flag & _available_modules:
					choices[label] = flag
			var smg_slot := slot.duplicate()
			smg_slot.choices = choices
			_slots.append(smg_slot)
	elif equipped is Remington870Weapon:
		_slots = SHOTGUN_SLOTS
		_mount_frame = equipped.model
		var fore_end := _mount_frame.get_node(^"ForeEndMount") as Marker3D
		_mounts = {&"ForeEnd": fore_end.position, &"Optic": equipped.model.optic_mount.position,
			&"Carrier": equipped.model.shell_carrier.position}
	elif equipped is AA12Weapon:
		_slots = AA12_SLOTS
		_mount_frame = equipped.model
		_mounts = {&"Finish": equipped.model.finish_point.position}
	else:
		_slots = []
		_mount_frame = equipped.get_node_or_null(^"Recoil/InspectionMounts") as Node3D
		_mounts = {}
		if _mount_frame != null:
			for marker: Marker3D in _mount_frame.get_children():
				_mounts[marker.name] = marker.position
			_mounts[&"Muzzle"] = _mount_frame.to_local(equipped.pistol.muzzle.global_position)
			for slot: Dictionary in SIDEARM_SLOTS:
				if _mounts.has(slot.name):
					_slots.append(slot)
	_title.text = "Осмотр оружия" if _slots.is_empty() else "Модули оружия"
	_build_slots()
	if hud != null and hud.visible:
		_hidden_hud = hud
		hud.hide()
	_synced_mask = -1
	sync_options(equipped.get_module_mask())
	show()
	set_process(true)
	_overlay.queue_redraw()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func sync_options(mask: int) -> void:
	if _synced_mask == mask:
		return
	if _synced_mask < 0:
		_display_mask = mask
	else:
		# Keep selections awaiting the host when an unrelated slot is acknowledged.
		var changed := _synced_mask ^ mask
		for slot_mask: int in _slot_masks:
			if changed & slot_mask:
				_display_mask = (_display_mask & ~slot_mask) | (mask & slot_mask)
	_synced_mask = mask
	_refresh_selection()


func _refresh_selection() -> void:
	for index in _buttons.size():
		var slot: Dictionary = _slots[index]
		var current := _display_mask & _slot_masks[index]
		var button := _buttons[index]
		var status := button.get_node("Status") as Label
		var choice_name: String = slot.choices.find_key(current)
		status.text = "%s  ·  %s" % [slot.key, choice_name] if slot.has("key") else choice_name
		button.set_pressed_no_signal(index == _selected_slot or current != 0)
		status.add_theme_color_override("font_color", ACCENT if button.button_pressed else MUTED)
		button.queue_redraw()
	if _selected_slot >= 0:
		var current := _display_mask & _slot_masks[_selected_slot]
		for option: Button in _options.get_children():
			option.set_pressed_no_signal(option.get_meta("flag") == current)
		_description.text = _module_description(current)
		if _rifle == null and (_slot_masks[_selected_slot] & _available_modules) == 0:
			_description.text = "Модели модулей пока недоступны."
		if current == HK416Model.Module.HAND_STOP and is_instance_valid(_rifle) and _rifle.sprint_to_fire_time > 0.0:
			_description.text += " −15% задержки выстрела после спринта."
		_description.visible = not _description.text.is_empty()
	_overlay.queue_redraw()


func _toggle_picker(index: int) -> void:
	if not _buttons[index].visible:
		return
	if index == _selected_slot:
		_close_picker()
		return
	_selected_slot = index
	var slot: Dictionary = _slots[index]
	_picker_title.text = slot.label
	for previous: Node in _options.get_children():
		_options.remove_child(previous)
		previous.queue_free()
	for choice_name: String in slot.choices:
		var flag: int = slot.choices[choice_name]
		var option := Button.new()
		option.theme_type_variation = &"ModuleOption"
		option.text = choice_name
		option.alignment = HORIZONTAL_ALIGNMENT_LEFT
		option.custom_minimum_size.y = 42.0
		option.toggle_mode = true
		option.set_meta("flag", flag)
		option.disabled = flag != 0 and not (_available_modules & flag)
		option.tooltip_text = _module_description(flag)
		option.accessibility_description = option.tooltip_text
		if option.disabled:
			option.text += "  ·  Недоступно"
		else:
			option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			option.pressed.connect(_choose_option.bind(index, flag))
		_options.add_child(option)
	_picker.show()
	_refresh_selection()


func _module_description(flag: int) -> String:
	if flag == HK416Model.Module.REFLEX and _rifle == null and (_available_modules & flag):
		return OPEN_REFLEX_DESCRIPTION
	if flag == HK416Model.Module.EXTENDED_MAGAZINE and weapon is M1911Weapon:
		var action := weapon.pistol as ModularSidearmAction
		return "Вмещает %d патронов. Нажмите R после установки, чтобы пополнить магазин." % action.extended_magazine_capacity
	return MODULE_DESCRIPTIONS.get(flag, "") if _rifle != null or (_available_modules & flag) else ""


func _close_picker() -> void:
	_selected_slot = -1
	_picker.hide()
	_refresh_selection()


func _choose_option(index: int, flag: int) -> void:
	if flag != 0 and not (_available_modules & flag):
		_refresh_selection()
		return
	var previous := _display_mask & _slot_masks[index]
	if previous != flag:
		_display_mask = (_display_mask & ~_slot_masks[index]) | flag
		if flag != 0:
			module_selected.emit(flag, true)
		else:
			module_selected.emit(previous, false)
	_refresh_selection()


func _cycle_slot(flag: int) -> void:
	var index := _slots_by_flag[flag]
	var choices: Array = _slots[index].choices.values()
	var current := choices.find(_display_mask & _slot_masks[index])
	_choose_option(index, choices[(current + 1) % choices.size()])


func close() -> void:
	if not visible:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and _overlay.is_ancestor_of(focused):
		focused.release_focus()
	_close_picker()
	hide()
	set_process(false)
	_restore_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	_restore_hud()


func _restore_hud() -> void:
	if is_instance_valid(_hidden_hud):
		_hidden_hud.show()
	_hidden_hud = null


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("weapon_modules"):
		close()
	elif event.is_action_pressed("ui_cancel"):
		if _selected_slot >= 0:
			var slot_button := _buttons[_selected_slot]
			_close_picker()
			slot_button.grab_focus()
		else:
			close()
	elif _slots_by_flag.has(HK416Model.Module.HOLOGRAPHIC) and event.is_action_pressed("quick_rifle"):
		_cycle_slot(HK416Model.Module.HOLOGRAPHIC)
	elif _slots_by_flag.has(HK416Model.Module.FOREGRIP) and event.is_action_pressed("quick_pistol"):
		_cycle_slot(HK416Model.Module.FOREGRIP)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_overlay.queue_redraw()


func _mount_position(slot: StringName) -> Vector3:
	if slot == &"Side" and _display_mask & HK416Model.Module.LASER and _mounts.has(&"LeftRail"):
		return _mounts[&"LeftRail"]
	return _mounts[slot]


func _draw_overlay() -> void:
	_overlay.draw_rect(Rect2(Vector2.ZERO, _overlay.size), Color(0.02, 0.035, 0.04, 0.28))
	if not is_instance_valid(_mount_frame) or not is_instance_valid(_camera):
		return
	for index in _buttons.size():
		var button := _buttons[index]
		if not button.visible:
			continue
		var slot: Dictionary = _slots[index]
		var mount := _mount_frame.to_global(_mount_position(slot.name))
		if _camera.is_position_behind(mount):
			continue
		var point := _camera.unproject_position(mount)
		if not Rect2(Vector2.ZERO, _overlay.size).has_point(point):
			continue
		var center := button.position + button.size * 0.5
		var to_mount := point - center
		var edge_distance := maxf(absf(to_mount.x), absf(to_mount.y))
		if edge_distance <= TILE_SIZE * 0.5:
			continue
		var edge := center + to_mount * (TILE_SIZE * 0.5 / edge_distance)
		var corner := Vector2(edge.x, point.y) if absf(to_mount.y) > absf(to_mount.x) else Vector2(point.x, edge.y)
		var elbow := edge.lerp(corner, 0.67)
		var color := Color(ACCENT, 0.85) if button.button_pressed else Color(MUTED, 0.64)
		_overlay.draw_polyline(PackedVector2Array([point, elbow, edge]), Color(0.03, 0.06, 0.07, 0.8), 3.5, true)
		_overlay.draw_polyline(PackedVector2Array([point, elbow, edge]), color, 1.25, true)
		_overlay.draw_circle(point, 4.0, Color("#0d1619"), true, -1.0, true)
		_overlay.draw_circle(point, 2.35, color, true, -1.0, true)


func _draw_icon(button: Button) -> void:
	var color := ACCENT if button.button_pressed else TEXT
	var center := button.size * 0.5
	match button.name:
		&"Muzzle":
			button.draw_rect(Rect2(center + Vector2(-12, -6), Vector2(24, 12)), color, false, 1.6, true)
			for x in [-6.0, 0.0, 6.0]:
				button.draw_line(center + Vector2(x, -3), center + Vector2(x, 3), color, 1.6, true)
		&"Optic":
			button.draw_rect(Rect2(center + Vector2(-12, -10), Vector2(24, 17)), color, false, 1.6, true)
			button.draw_line(center + Vector2(-10, 11), center + Vector2(10, 11), color, 1.6, true)
			button.draw_circle(center + Vector2(0, -2), 2.0, color, true, -1.0, true)
		&"Side":
			button.draw_rect(Rect2(center + Vector2(-11, -9), Vector2(22, 18)), color, false, 1.6, true)
			for y in [-4.0, 0.0, 4.0]:
				button.draw_line(center + Vector2(-7, y), center + Vector2(7, y), color, 1.6, true)
		&"Grip":
			button.draw_rect(Rect2(center + Vector2(-12, -11), Vector2(24, 5)), color, false, 1.6, true)
			button.draw_rect(Rect2(center + Vector2(-5, -6), Vector2(10, 18)), color, false, 1.6, true)
		&"ForeEnd":
			button.draw_rect(Rect2(center + Vector2(-15, -6), Vector2(30, 13)), color, false, 1.6, true)
			for x in [-10.0, -2.0, 6.0]:
				button.draw_line(center + Vector2(x, 0), center + Vector2(x + 4.0, 0), color, 1.6, true)
		&"Carrier":
			button.draw_rect(Rect2(center + Vector2(-15, -6), Vector2(30, 13)), color, false, 1.6, true)
			for x in [-10.0, -5.0, 0.0, 5.0, 10.0]:
				button.draw_line(center + Vector2(x, -10), center + Vector2(x, 11), color, 1.6, true)
		&"Magazine":
			var profile := PackedVector2Array([center + Vector2(-6, -12), center + Vector2(7, -12), center + Vector2(5, 2),
					center + Vector2(1, 13), center + Vector2(-11, 9), center + Vector2(-7, -2), center + Vector2(-6, -12)])
			button.draw_polyline(profile, color, 1.6, true)
