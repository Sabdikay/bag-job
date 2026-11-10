extends CanvasLayer
## Reads host progress; no local timer can complete the interaction.

var _panel: PanelContainer
var _title: Label
var _detail: Label
var _bar: ProgressBar
var _steps: Array[Label] = []


func _ready() -> void:
	layer = 5
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_panel.custom_minimum_size = Vector2(380, 106)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.045, 0.055, 0.94)
	style.border_color = Color("78d9bb")
	style.border_width_left = 3
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	_resize()
	get_viewport().size_changed.connect(_resize)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	_panel.add_child(column)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 19)
	column.add_child(_title)
	_bar = ProgressBar.new()
	_bar.max_value = 5.0
	_bar.custom_minimum_size.y = 9
	_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("78d9bb")
	_bar.add_theme_stylebox_override("fill", fill)
	column.add_child(_bar)
	var steps := HBoxContainer.new()
	column.add_child(steps)
	for index: int in range(5):
		var step := Label.new()
		step.text = "ZIP" if index == 4 else "LOAD %d" % (index + 1)
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		step.add_theme_font_size_override("font_size", 12)
		steps.add_child(step)
		_steps.append(step)
	_detail = Label.new()
	_detail.add_theme_font_size_override("font_size", 14)
	_detail.modulate = Color("acc1c6")
	column.add_child(_detail)
	_panel.hide()


func _resize() -> void:
	_panel.position = get_viewport().get_visible_rect().size * 0.5 + Vector2(-190, 65)


func _process(_delta: float) -> void:
	var actor := get_parent() as CharacterBody3D
	_panel.visible = actor._is_local_player and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if not _panel.visible:
		return
	var station := actor.interaction_ray.get_collider() as CashPackingStation
	if station == null:
		_panel.hide()
		return
	var batches: int = station.packed_batches
	_bar.value = 5.0 if station.sealed else float(batches) + station.stage_progress
	for index: int in range(_steps.size()):
		_steps[index].modulate = Color("78d9bb") if station.sealed or index < batches else Color("80949c")
	if station.sealed:
		_title.text = "PACKED. NOW GET IT OUT."
		_detail.text = "Take the duffel — packing does not secure the loot"
	elif actor.camera.global_position.distance_to(station.global_position + Vector3.UP) > 2.5:
		_title.text = "STEP CLOSER"
		_detail.text = "Get within reach of the cash, then hold E"
	elif actor.loot_carrier.held_loot != null or actor._safe_carrying:
		_title.text = "FREE YOUR HANDS"
		_detail.text = "Put down what you are carrying first"
	elif station.operator_peer_id != 0 and station.operator_peer_id != actor.owner_peer_id:
		_title.text = "TEAMMATE IS PACKING"
		_detail.text = "One packer per duffel — cover them or carry other loot"
	else:
		_title.text = "ZIP THE DUFFEL" if batches == 4 else "PACK CASH  /  %d OF 4" % batches
		_detail.text = "HOLD E  •  Zip to finish" if batches == 4 else "HOLD E  •  Completed loads stay packed"
