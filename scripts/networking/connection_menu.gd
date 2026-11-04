class_name ConnectionMenu
extends CanvasLayer

signal offline_requested
signal host_requested
signal refresh_requested
signal join_requested(index: int)
signal invite_requested
signal leave_requested

@onready var _status: Label = %Status
@onready var _host: Button = %Host
@onready var _refresh: Button = %Refresh
@onready var _join: Button = %Join
@onready var _lobbies: OptionButton = %Lobbies
@onready var _invite: Button = %Invite
@onready var _leave: Button = %Leave


func _ready() -> void:
	%Offline.pressed.connect(offline_requested.emit)
	_host.pressed.connect(host_requested.emit)
	_refresh.pressed.connect(refresh_requested.emit)
	_join.pressed.connect(func() -> void: join_requested.emit(_lobbies.selected))
	_invite.pressed.connect(invite_requested.emit)
	_leave.pressed.connect(leave_requested.emit)
	set_session_active(false, false)


func set_status(message: String) -> void:
	_status.text = message


func set_steam_available(available: bool) -> void:
	_host.disabled = not available
	_refresh.disabled = not available
	_join.disabled = not available or _lobbies.item_count == 0


func set_lobby_results(labels: Array[String]) -> void:
	_lobbies.clear()
	for label: String in labels:
		_lobbies.add_item(label)
	_join.disabled = labels.is_empty()


func set_session_active(active: bool, is_host: bool) -> void:
	_invite.visible = active and is_host
	_leave.visible = active
	_host.visible = not active
	_refresh.visible = not active
	_join.visible = not active
	_lobbies.visible = not active
