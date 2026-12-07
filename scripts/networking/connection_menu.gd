class_name ConnectionMenu
extends CanvasLayer

signal offline_requested
signal host_requested
signal refresh_requested
signal join_requested(index: int)
signal invite_requested
signal leave_requested
signal lan_host_requested
signal lan_join_requested(address: String)

@export var show_auirel: bool = false

@onready var _status: Label = %Status
@onready var _host: Button = %Host
@onready var _refresh: Button = %Refresh
@onready var _join: Button = %Join
@onready var _lobbies: OptionButton = %Lobbies
@onready var _invite: Button = %Invite
@onready var _leave: Button = %Leave
@onready var _offline: Button = %Offline
@onready var _auirel: Button = %Auirel
var _zombie_mode: Button
@onready var _settings: Button = get_node_or_null("%Settings") as Button
@onready var _host_lan: Button = get_node_or_null("%HostLan") as Button
@onready var _join_lan: Button = get_node_or_null("%JoinLan") as Button
@onready var _lan_address: LineEdit = get_node_or_null("%LanAddress") as LineEdit
@onready var _lan_actions: Control = get_node_or_null("%LanActions") as Control


func _ready() -> void:
	_offline.pressed.connect(offline_requested.emit)
	_auirel.pressed.connect(_on_auirel_pressed)
	_zombie_mode = Button.new()
	_zombie_mode.name = "ZombieMode"
	_zombie_mode.text = "Зомби-режим · Ночь"
	_zombie_mode.custom_minimum_size = _auirel.custom_minimum_size
	_auirel.get_parent().add_child(_zombie_mode)
	_auirel.get_parent().move_child(_zombie_mode, _auirel.get_index() + 1)
	_zombie_mode.pressed.connect(_on_zombie_pressed)
	_zombie_mode.visible = _auirel.visible
	_host.pressed.connect(host_requested.emit)
	_refresh.pressed.connect(refresh_requested.emit)
	_join.pressed.connect(func() -> void: join_requested.emit(_lobbies.selected))
	_invite.pressed.connect(invite_requested.emit)
	_leave.pressed.connect(leave_requested.emit)
	if _settings:
		_settings.pressed.connect(_on_settings_pressed)
	if _host_lan:
		_host_lan.pressed.connect(lan_host_requested.emit)
	if _join_lan and _lan_address:
		_join_lan.pressed.connect(func() -> void: lan_join_requested.emit(_lan_address.text.strip_edges()))
	set_session_active(false, false)


func _on_settings_pressed() -> void:
	var settings_menu := get_node_or_null("/root/SettingsMenu")
	if settings_menu != null and settings_menu.has_method("open_settings"):
		settings_menu.open_settings()


func _on_auirel_pressed() -> void:
	var settings_menu := get_node_or_null("/root/SettingsMenu")
	if settings_menu != null:
		settings_menu.travel_between_levels()


func _on_zombie_pressed() -> void:
	var settings_menu := get_node_or_null("/root/SettingsMenu")
	if settings_menu != null and settings_menu.has_method("open_zombie_mode"):
		settings_menu.open_zombie_mode()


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
	_auirel.visible = show_auirel and not active
	if _zombie_mode != null:
		_zombie_mode.visible = _auirel.visible
	if _lan_actions:
		_lan_actions.visible = not active
