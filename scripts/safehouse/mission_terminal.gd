extends CanvasLayer

signal departure_requested

@onready var _launch: Button = %Launch
@onready var _close: Button = %Close

var _actor: CharacterBody3D
var _mouse_mode: Input.MouseMode


func _ready() -> void:
	hide()
	_close.pressed.connect(close)
	_launch.pressed.connect(_depart)


func open_for(actor: CharacterBody3D) -> void:
	if visible:
		return
	_actor = actor
	_actor.set_interaction_menu_open(true)
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	_launch.grab_focus()


func close() -> void:
	hide()
	if is_instance_valid(_actor):
		_actor.set_interaction_menu_open(false)
		Input.mouse_mode = _mouse_mode
	_actor = null


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close()


func _depart() -> void:
	close()
	departure_requested.emit()
