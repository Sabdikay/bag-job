extends CanvasLayer

var _label: Label


func _ready() -> void:
	layer = 5
	_label = Label.new()
	_label.position = Vector2(26, 112)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color("a9e8cd"))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_label.hide()


func _process(_delta: float) -> void:
	var actor := get_parent() as CharacterBody3D
	_label.visible = actor._is_local_player and not actor.suppress_cash_pocket_reach and actor.pocket_cash > 0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_label.text = "POCKET CASH  $%d  /  NOT SECURED" % actor.pocket_cash
