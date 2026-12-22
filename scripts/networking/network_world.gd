class_name NetworkWorld
extends Node3D
## Steam lobby/listen-server session shell for the greybox vertical slice.

const PlayerSettings := preload("res://scripts/game_settings.gd")
const MAX_PLAYERS: int = 4
const DEVELOPMENT_APP_ID: int = 480
const PROTOCOL: String = "bag-job-w2-v25"
const LOBBY_TYPE_FRIENDS_ONLY: int = 1
const LOBBY_COMPARISON_EQUAL: int = 0
const CHAT_ROOM_ENTER_SUCCESS: int = 1
const RESULT_OK: int = 1
const DEFAULT_PORT: int = 7777

@export var start_offline: bool = false
@export var player_scene: PackedScene
@export var spawn_paths: Array[NodePath] = []

@onready var _menu: CanvasLayer = $ConnectionMenu
@onready var _host_player: CharacterBody3D = $TestPlayer
var _weapon_stands: Array[PistolPickup] = []

var _steam: Object
var _steam_peer: MultiplayerPeer
var _steam_ready: bool = false
var _lobby_id: int = 0
var _peer_players: Dictionary = {}
var _lobby_results: Array[int] = []
var round_generation: int = 0
var _restart_pending: bool = false
var _grenade_serial: int = 0
var _initial_choice_pending: bool = true
static var _steam_initialized: bool = false


func _ready() -> void:
	_host_player.owner_peer_id = 1
	_host_player.set_multiplayer_authority(1)
	_attach_transform_synchronizer(_host_player, 1)
	_bind_prop_replication()
	_peer_players[1] = _host_player
	_connect_multiplayer_signals()
	_connect_menu_signals()
	_initialize_steam()
	if not _process_command_line_args():
		call_deferred("_start_initial_session")


func _start_initial_session() -> void:
	if not _initial_choice_pending:
		return
	if start_offline:
		play_offline()
	else:
		_show_session_menu()


func _bind_prop_replication() -> void:
	_weapon_stands.clear()
	for child: Node in $Props.find_children("*", "CollisionObject3D", true, false):
		if child is PistolPickup:
			_weapon_stands.append(child)
	_attach_world_synchronizer($Props/Safe, [&".:position", &".:rotation", &".:opening_time"])
	_attach_world_synchronizer($Props/Brilliant, [&".:position", &".:rotation"])
	for stand in _weapon_stands:
		var properties: Array[StringName] = [&".:taken"]
		if stand.weapon.kind == PistolWeapon.Kind.VECTOR:
			properties.append_array([&".:position", &".:rotation", &".:display_modules"])
		_attach_world_synchronizer(stand, properties, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	_attach_world_synchronizer($Props/MoneyBag, [&".:position", &".:rotation"])
	_attach_world_synchronizer($Props/CashPacking, [
		&".:packed_batches", &".:stage_progress", &".:operator_peer_id", &".:sealed"
	])
	_attach_world_synchronizer($Props/CashPacking/Duffel, [&".:position", &".:rotation"])
	for cash: Node in $Props/MoneyDisplay.get_children():
		if cash is LooseCashPickup:
			_attach_world_synchronizer(cash, [&".:collector_peer_id"], SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	for prop: Node in $Props/Furniture.get_children():
		if prop is PhysicalFurniture:
			_attach_world_synchronizer(prop, [&".:position", &".:rotation", &".:active_grip", &".:hold_mode"])


func can_restart_round() -> bool:
	return multiplayer.is_server() and not _restart_pending and is_round_active()


func is_round_active() -> bool:
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	if peer is OfflineMultiplayerPeer:
		# The offline room is already simulated even while the connection overlay
		# is visible (including when Steam initialization fails).
		return true
	return peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func is_waiting_for_session_choice() -> bool:
	# Player input can arrive while children are becoming ready, before _menu is bound.
	return is_inside_tree() and is_instance_valid(_menu) and _menu.visible \
		and multiplayer.multiplayer_peer is OfflineMultiplayerPeer


func restart_round() -> bool:
	if not can_restart_round():
		return false
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_restart_round(round_generation + 1)
	else:
		_restart_round.rpc(round_generation + 1)
	return true


@rpc("authority", "call_local", "reliable")
func _restart_round(generation: int) -> void:
	if generation <= round_generation or _restart_pending:
		return
	_restart_pending = true
	call_deferred("_finish_round_restart", generation)


func _finish_round_restart(generation: int) -> void:
	if RoundRestarter.restart(self, _peer_players, _weapon_stands):
		round_generation = generation
		_bind_prop_replication()
		if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
			_menu.visible = false
			_menu.call("set_session_active", false, false)
		var settings := get_node_or_null("/root/SettingsMenu")
		if settings != null and settings.visible:
			settings.close_settings()
		_set_status("Round restarted")
	else:
		push_error("Round restart failed: authored Props could not be rebuilt.")
	_restart_pending = false


@rpc("authority", "call_remote", "reliable")
func _sync_round_generation(generation: int) -> void:
	# A newly joined host may have a lower counter than the previous session.
	round_generation = generation


func _exit_tree() -> void:
	leave_session(false)


func play_offline() -> void:
	leave_session()
	_set_status("Offline walkthrough")
	_menu.call("set_session_active", false, false)
	_menu.visible = false
	_host_player.call("configure_network_owner", 1)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func host_steam_lobby() -> void:
	if not _steam_ready:
		_set_status("Steam is unavailable. Start the game through Steam.")
		return
	leave_session()
	_set_status("Creating a friends-only Steam lobby…")
	_steam.call("createLobby", LOBBY_TYPE_FRIENDS_ONLY, MAX_PLAYERS)


func refresh_steam_lobbies() -> void:
	if not _steam_ready:
		_set_status("Steam is unavailable.")
		return
	_set_status("Searching for BAG JOB lobbies…")
	_steam.call("addRequestLobbyListStringFilter", "protocol", PROTOCOL, LOBBY_COMPARISON_EQUAL)
	_steam.call("addRequestLobbyListFilterSlotsAvailable", 1)
	_steam.call("addRequestLobbyListResultCountFilter", 30)
	_steam.call("requestLobbyList")


func join_selected_lobby(index: int) -> void:
	if index < 0 or index >= _lobby_results.size():
		_set_status("Select a lobby first.")
		return
	join_steam_lobby(_lobby_results[index])


func join_steam_lobby(lobby_id: int) -> void:
	if not _steam_ready or lobby_id <= 0:
		_set_status("Invalid or unavailable Steam lobby.")
		return
	leave_session()
	_lobby_id = lobby_id
	_set_status("Joining Steam lobby %s…" % lobby_id)
	_steam.call("joinLobby", lobby_id)


func request_interaction(target: Node3D) -> void:
	var target_path: NodePath = target.get_path() if is_instance_valid(target) else NodePath()
	if multiplayer.is_server():
		_execute_interaction(multiplayer.get_unique_id(), target_path)
	else:
		_request_interaction.rpc_id(1, target_path, round_generation)


func request_throw(released: bool = false) -> void:
	if multiplayer.is_server():
		_execute_throw(multiplayer.get_unique_id(), released)
	else:
		_request_throw.rpc_id(1, round_generation, released)


func request_quick_slot(slot: int) -> void:
	if multiplayer.is_server():
		_host_player.server_select_quick_slot(slot)
	else:
		_request_quick_slot.rpc_id(1, slot, round_generation)


func request_drop_weapon() -> void:
	if multiplayer.is_server():
		_host_player.server_drop_weapon()
	else:
		_request_drop_weapon.rpc_id(1, round_generation)


func request_weapon_module(kind: PistolWeapon.Kind, flag: int, enabled: bool) -> void:
	if multiplayer.is_server():
		_host_player.server_set_weapon_module(flag, enabled)
	else:
		_request_weapon_module.rpc_id(1, kind, flag, enabled, round_generation)


func request_player_avatar(avatar: int) -> void:
	if multiplayer.is_server():
		_apply_player_avatar(multiplayer.get_unique_id(), avatar)
	else:
		_request_player_avatar.rpc_id(1, avatar, round_generation)


func request_robber_mask() -> void:
	if multiplayer.is_server():
		_host_player.server_toggle_robber_mask()
	else:
		_request_robber_mask.rpc_id(1, round_generation)


@rpc("any_peer", "call_remote", "reliable")
func _request_player_avatar(avatar: int, generation: int) -> void:
	if multiplayer.is_server() and generation == round_generation and not _restart_pending:
		_apply_player_avatar(multiplayer.get_remote_sender_id(), avatar)


@rpc("any_peer", "call_remote", "reliable")
func _request_robber_mask(generation: int) -> void:
	if multiplayer.is_server() and generation == round_generation and not _restart_pending:
		var player := _peer_players.get(multiplayer.get_remote_sender_id()) as CharacterBody3D
		if is_instance_valid(player):
			player.server_toggle_robber_mask()


func _apply_player_avatar(peer_id: int, avatar: int) -> void:
	var player := _peer_players.get(peer_id) as CharacterBody3D
	if _restart_pending or not is_instance_valid(player) or avatar != PlayerSettings.normalize_avatar(avatar) or avatar == player.avatar_kind:
		return
	player.avatar_kind = avatar
	player.robber_mask_on = false


func launch_grenade(kind: int, release: Transform3D, launch_velocity: Vector3, thrower_peer_id: int = 0) -> void:
	if not multiplayer.is_server() or _restart_pending:
		return
	_grenade_serial += 1
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		GameGrenade.spawn(self, _grenade_serial, kind, release, launch_velocity, _peer_players.get(thrower_peer_id) as PhysicsBody3D)
	else:
		_rpc_launch_grenade.rpc(round_generation, _grenade_serial, kind, release, launch_velocity, thrower_peer_id)


func finish_grenade(serial: int, kind: int, origin: Vector3) -> void:
	if multiplayer.is_server() and not _restart_pending:
		_rpc_finish_grenade.rpc(round_generation, serial, kind, origin)


func broadcast_revolver_cartridges(peer_id: int, spent: int, live: int, poses: Array[Transform3D], inherited: Vector3) -> void:
	if multiplayer.is_server() and not _restart_pending and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_revolver_cartridges.rpc(round_generation, peer_id, spent, live, poses, inherited)


@rpc("authority", "call_remote", "reliable")
func _rpc_revolver_cartridges(generation: int, peer_id: int, spent: int, live: int, poses: Array[Transform3D], inherited: Vector3) -> void:
	if generation != round_generation or _restart_pending:
		return
	var actor := _peer_players.get(peer_id) as CharacterBody3D
	if actor != null and is_instance_valid(actor._body_revolver):
		var model := actor._body_revolver.get_child(0) as CartoonRevolver
		RevolverWeapon.spawn_ejected_cartridges(self, model, actor, spent, live, poses, inherited)


@rpc("authority", "call_local", "reliable")
func _rpc_launch_grenade(generation: int, serial: int, kind: int, release: Transform3D, launch_velocity: Vector3, thrower_peer_id: int) -> void:
	if generation == round_generation:
		GameGrenade.spawn(self, serial, kind, release, launch_velocity, _peer_players.get(thrower_peer_id) as PhysicsBody3D)


@rpc("authority", "call_local", "reliable")
func _rpc_finish_grenade(generation: int, serial: int, kind: int, origin: Vector3) -> void:
	if generation == round_generation:
		GameGrenade.finish(self, serial, kind, origin)


func request_weapon_fire() -> void:
	if multiplayer.is_server():
		_fire_player_weapon(multiplayer.get_unique_id())
	else:
		_request_weapon_fire.rpc_id(1, round_generation)


func request_weapon_fire_release() -> void:
	if multiplayer.is_server():
		_release_player_weapon(multiplayer.get_unique_id())
	else:
		_request_weapon_fire_release.rpc_id(1, round_generation)


@rpc("any_peer", "call_remote", "reliable")
func _request_weapon_fire(generation: int) -> void:
	if multiplayer.is_server() and generation == round_generation and not _restart_pending:
		_fire_player_weapon(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _request_weapon_fire_release(generation: int) -> void:
	if multiplayer.is_server() and generation == round_generation and not _restart_pending:
		_release_player_weapon(multiplayer.get_remote_sender_id())


func _fire_player_weapon(peer_id: int) -> void:
	var player := _peer_players.get(peer_id) as CharacterBody3D
	if is_instance_valid(player):
		player.server_fire_weapon()


func _release_player_weapon(peer_id: int) -> void:
	var player := _peer_players.get(peer_id) as CharacterBody3D
	if is_instance_valid(player):
		player.server_release_weapon_fire()


func request_weapon_reload() -> void:
	if multiplayer.is_server():
		_reload_player_weapon(multiplayer.get_unique_id())
	else:
		_request_weapon_reload.rpc_id(1, round_generation)


@rpc("any_peer", "call_remote", "reliable")
func _request_weapon_reload(generation: int) -> void:
	if multiplayer.is_server() and generation == round_generation:
		_reload_player_weapon(multiplayer.get_remote_sender_id())


func _reload_player_weapon(peer_id: int) -> void:
	var player := _peer_players.get(peer_id) as CharacterBody3D
	if is_instance_valid(player):
		player.server_reload_weapon()


func request_taunt(hand_mode: int = -1, smoke_state: int = 0) -> void:
	if multiplayer.is_server():
		_execute_taunt(multiplayer.get_unique_id(), hand_mode, smoke_state)
	else:
		_request_taunt.rpc_id(1, hand_mode, smoke_state, round_generation)


func request_cancel_taunt() -> void:
	if multiplayer.is_server():
		_execute_cancel_taunt(multiplayer.get_unique_id())
	else:
		_request_cancel_taunt.rpc_id(1, round_generation)


func submit_player_input(
	movement: Vector2, sprinting: bool, jumping: bool, yaw: float, pitch: float,
	aim_offset: Vector2 = Vector2.ZERO, crouching: bool = false, interacting: bool = false, pullback: float = 0.0,
	aiming: bool = false
) -> void:
	if multiplayer.is_server():
		_execute_player_input(
			multiplayer.get_unique_id(), movement, sprinting, jumping,
			yaw, pitch, aim_offset, crouching, interacting, round_generation, pullback, aiming
		)
	else:
		_submit_player_input.rpc_id(
			1, movement, sprinting, jumping, yaw, pitch, aim_offset, crouching, interacting, round_generation, pullback, aiming
		)


func request_reset() -> void:
	if multiplayer.is_server():
		_execute_reset(multiplayer.get_unique_id())
	else:
		_request_reset.rpc_id(1, round_generation)


func invite_friends() -> void:
	if _steam_ready and _lobby_id > 0:
		_steam.call("activateGameOverlayInviteDialog", _lobby_id)


func leave_session(restore_weapons: bool = true) -> void:
	_initial_choice_pending = false
	if restore_weapons:
		for stand in _weapon_stands:
			if is_instance_valid(stand):
				stand.reset_pickup()
	if _lobby_id > 0 and _steam_ready:
		_steam.call("leaveLobby", _lobby_id)
	_lobby_id = 0
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_steam_peer = null
	for peer_id: int in _peer_players.keys():
		if peer_id != 1:
			_remove_player(peer_id)
	_peer_players = {1: _host_player}
	_host_player.set_multiplayer_authority(1)
	_host_player.call("configure_network_owner", 1)


func _initialize_steam() -> void:
	if not Engine.has_singleton("Steam") or not ClassDB.class_exists(&"SteamMultiplayerPeer"):
		_set_status("Steam runtime not loaded; offline mode is available.")
		_menu.call("set_steam_available", false)
		return
	_steam = Engine.get_singleton("Steam")
	_connect_steam_signal(&"lobby_created", _on_lobby_created)
	_connect_steam_signal(&"lobby_joined", _on_lobby_joined)
	_connect_steam_signal(&"lobby_match_list", _on_lobby_match_list)
	_connect_steam_signal(&"join_requested", _on_join_requested)
	_connect_steam_signal(&"lobby_kicked", _on_lobby_kicked)
	if not _steam_initialized:
		_steam_initialized = bool(_steam.call("steamInit", _configured_app_id(), true))
	_steam_ready = _steam_initialized
	_menu.call("set_steam_available", _steam_ready)
	if _steam_ready:
		_set_status("Steam ready — %s" % String(_steam.call("getPersonaName")))
		_join_lobby_from_command_line()
	else:
		_set_status("Steam initialization failed. Start Steam and launch the build through it.")


func _configured_app_id() -> int:
	return int(ProjectSettings.get_setting("steam/app_id", DEVELOPMENT_APP_ID))


func _connect_steam_signal(signal_name: StringName, callable: Callable) -> void:
	if _steam.has_signal(signal_name) and not _steam.is_connected(signal_name, callable):
		_steam.connect(signal_name, callable)


func _connect_multiplayer_signals() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _connect_menu_signals() -> void:
	_menu.connect("offline_requested", play_offline)
	_menu.connect("host_requested", host_steam_lobby)
	_menu.connect("refresh_requested", refresh_steam_lobbies)
	_menu.connect("join_requested", join_selected_lobby)
	_menu.connect("invite_requested", invite_friends)
	_menu.connect("leave_requested", leave_session)
	if _menu.has_signal("lan_host_requested"):
		_menu.connect("lan_host_requested", host_enet)
	if _menu.has_signal("lan_join_requested"):
		_menu.connect("lan_join_requested", _on_lan_join_requested)
	var session_button := get_node_or_null("HUD/Overlay/SessionButton") as Button
	if session_button != null:
		session_button.pressed.connect(_show_session_menu)
	var hud_settings_btn := get_node_or_null("HUD/Overlay/SettingsButton") as Button
	if hud_settings_btn:
		hud_settings_btn.pressed.connect(func() -> void:
			var sm := get_node_or_null("/root/SettingsMenu")
			if sm and sm.has_method("open_settings"):
				sm.open_settings()
		)


func host_enet(port: int = DEFAULT_PORT) -> Error:
	leave_session()
	var peer := ENetMultiplayerPeer.new()
	var error: Error = peer.create_server(port, MAX_PLAYERS)
	if error != OK:
		_set_status("ENet host failed on port %d (%s)." % [port, error_string(error)])
		print("[Multiplayer] ERROR: ENet host failed on port %d: %s" % [port, error_string(error)])
		return error
	multiplayer.multiplayer_peer = peer
	_menu.call("set_session_active", true, true)
	_set_status("Hosting LAN on port %d (1/%s)" % [port, MAX_PLAYERS])
	print("[Multiplayer] Host started on port %d (local peer_id=1)" % port)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return OK


func join_enet(address: String = "127.0.0.1", port: int = DEFAULT_PORT) -> Error:
	leave_session()
	var peer := ENetMultiplayerPeer.new()
	var error: Error = peer.create_client(address, port)
	if error != OK:
		_set_status("ENet join to %s:%d failed (%s)." % [address, port, error_string(error)])
		print("[Multiplayer] ERROR: ENet join to %s:%d failed: %s" % [address, port, error_string(error)])
		return error
	multiplayer.multiplayer_peer = peer
	_menu.call("set_session_active", true, false)
	_set_status("Connecting to LAN %s:%d…" % [address, port])
	print("[Multiplayer] Connecting to host at %s:%d..." % [address, port])
	return OK


func _on_lan_join_requested(address_str: String) -> void:
	var host: String = "127.0.0.1"
	var port: int = DEFAULT_PORT
	if not address_str.is_empty():
		if ":" in address_str:
			var parts: PackedStringArray = address_str.split(":")
			host = parts[0]
			if parts.size() > 1 and parts[1].is_valid_int():
				port = int(parts[1])
		else:
			host = address_str
	join_enet(host, port)


func _show_session_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu.visible = true


func _on_lobby_created(result: int, lobby_id: int) -> void:
	if result != RESULT_OK:
		_set_status("Steam could not create the lobby (result %s)." % result)
		return
	_lobby_id = lobby_id
	_steam.call("setLobbyData", lobby_id, "protocol", PROTOCOL)
	_steam.call("setLobbyData", lobby_id, "name", "%s's BAG JOB" % String(_steam.call("getPersonaName")))
	_steam.call("setLobbyData", lobby_id, "build", String(ProjectSettings.get_setting("application/config/version", "dev")))
	_steam.call("setLobbyJoinable", lobby_id, true)
	_steam_peer = ClassDB.instantiate(&"SteamMultiplayerPeer") as MultiplayerPeer
	var error: Error = _steam_peer.call("host_with_lobby", lobby_id)
	if error != OK:
		_set_status("Steam transport failed to host (%s)." % error_string(error))
		leave_session()
		return
	multiplayer.multiplayer_peer = _steam_peer
	_menu.call("set_session_active", true, true)
	_set_status("Hosting 1/%s — invite friends through Steam" % MAX_PLAYERS)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_lobby_joined(lobby_id: int, _permissions: int, _locked: bool, response: int) -> void:
	if response != CHAT_ROOM_ENTER_SUCCESS:
		_set_status("Steam rejected the lobby join (response %s)." % response)
		return
	_lobby_id = lobby_id
	if int(_steam.call("getLobbyOwner", lobby_id)) == int(_steam.call("getSteamID")):
		return
	if String(_steam.call("getLobbyData", lobby_id, "protocol")) != PROTOCOL:
		_set_status("This lobby uses an incompatible BAG JOB protocol.")
		leave_session()
		return
	_steam_peer = ClassDB.instantiate(&"SteamMultiplayerPeer") as MultiplayerPeer
	var error: Error = _steam_peer.call("connect_to_lobby", lobby_id)
	if error != OK:
		_set_status("Steam transport failed to connect (%s)." % error_string(error))
		leave_session()
		return
	multiplayer.multiplayer_peer = _steam_peer
	_menu.call("set_session_active", true, false)
	_set_status("Connecting to host…")


func _on_lobby_match_list(lobbies: Array) -> void:
	_lobby_results.clear()
	var labels: Array[String] = []
	for lobby_variant: Variant in lobbies:
		var lobby_id: int = int(lobby_variant)
		_lobby_results.append(lobby_id)
		var lobby_name: String = String(_steam.call("getLobbyData", lobby_id, "name"))
		labels.append(lobby_name if not lobby_name.is_empty() else "BAG JOB lobby %s" % lobby_id)
	_menu.call("set_lobby_results", labels)
	_set_status("Found %s compatible lobby/lobbies." % labels.size())


func _on_join_requested(lobby_id: int, _steam_id: int) -> void:
	join_steam_lobby(lobby_id)


func _on_lobby_kicked(_lobby_id_value: int, _admin_id: int, _disconnected: int) -> void:
	_handle_session_ended("Removed from the Steam lobby.")


func _on_connected_to_server() -> void:
	print("[Multiplayer] Connected to server successfully! My unique peer_id is %d" % multiplayer.get_unique_id())
	_host_player.call("configure_network_owner", 1)
	_set_status("Connected — registering player…")
	var settings := get_node("/root/GameSettings") as PlayerSettings
	_register_player.rpc_id(1, settings.player_avatar)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_connection_failed() -> void:
	print("[Multiplayer] Connection failed.")
	_handle_session_ended("Could not connect to the host.")


func _on_server_disconnected() -> void:
	print("[Multiplayer] Disconnected from host.")
	_handle_session_ended("The host left the game.")


func _on_peer_connected(peer_id: int) -> void:
	print("[Multiplayer] Peer connected: %d (is_server=%s)" % [peer_id, multiplayer.is_server()])
	if multiplayer.is_server():
		_set_status("Peer %s connected; waiting for registration…" % peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	print("[Multiplayer] Peer disconnected: %d" % peer_id)
	if multiplayer.is_server() and _peer_players.has(peer_id):
		_remove_player_everywhere.rpc(peer_id)
		_set_status("Player %s left (%s/%s)." % [peer_id, _peer_players.size(), MAX_PLAYERS])


@rpc("any_peer", "call_remote", "reliable")
func _request_interaction(target_path: NodePath, generation: int) -> void:
	if multiplayer.is_server() and generation == round_generation and not _restart_pending:
		_execute_interaction(multiplayer.get_remote_sender_id(), target_path)


@rpc("any_peer", "call_remote", "reliable")
func _request_throw(generation: int, released: bool) -> void:
	if multiplayer.is_server() and generation == round_generation and not _restart_pending:
		_execute_throw(multiplayer.get_remote_sender_id(), released)


@rpc("any_peer", "call_remote", "reliable")
func _request_quick_slot(slot: int, generation: int) -> void:
	if not multiplayer.is_server() or generation != round_generation or _restart_pending:
		return
	var player := _peer_players.get(multiplayer.get_remote_sender_id()) as CharacterBody3D
	if is_instance_valid(player):
		player.server_select_quick_slot(slot)


@rpc("any_peer", "call_remote", "reliable")
func _request_drop_weapon(generation: int) -> void:
	if not multiplayer.is_server() or generation != round_generation or _restart_pending:
		return
	var player := _peer_players.get(multiplayer.get_remote_sender_id()) as CharacterBody3D
	if is_instance_valid(player):
		player.server_drop_weapon()


@rpc("any_peer", "call_remote", "reliable")
func _request_weapon_module(kind: PistolWeapon.Kind, flag: int, enabled: bool, generation: int) -> void:
	if not multiplayer.is_server() or generation != round_generation or _restart_pending:
		return
	var player := _peer_players.get(multiplayer.get_remote_sender_id()) as CharacterBody3D
	if is_instance_valid(player) and player.equipped_weapon_kind == kind:
		player.server_set_weapon_module(flag, enabled)


@rpc("any_peer", "call_remote", "reliable")
func _request_taunt(hand_mode: int, smoke_state: int, generation: int) -> void:
	if multiplayer.is_server() and generation == round_generation and not _restart_pending:
		_execute_taunt(multiplayer.get_remote_sender_id(), hand_mode, smoke_state)


@rpc("any_peer", "call_remote", "reliable")
func _request_cancel_taunt(generation: int) -> void:
	if multiplayer.is_server() and generation == round_generation and not _restart_pending:
		_execute_cancel_taunt(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _submit_player_input(
	movement: Vector2, sprinting: bool, jumping: bool, yaw: float, pitch: float,
	aim_offset: Vector2, crouching: bool, interacting: bool, generation: int, pullback: float = 0.0, aiming: bool = false
) -> void:
	if multiplayer.is_server():
		_execute_player_input(
			multiplayer.get_remote_sender_id(), movement, sprinting, jumping,
			yaw, pitch, aim_offset, crouching, interacting, generation, pullback, aiming
		)


@rpc("any_peer", "call_remote", "reliable")
func _request_reset(generation: int) -> void:
	if multiplayer.is_server() and generation == round_generation and not _restart_pending:
		_execute_reset(multiplayer.get_remote_sender_id())


func _execute_interaction(peer_id: int, target_path: NodePath) -> void:
	var player: CharacterBody3D = _peer_players.get(peer_id) as CharacterBody3D
	if not is_instance_valid(player):
		return
	var target: Node3D = get_node_or_null(target_path) as Node3D if not target_path.is_empty() else null
	player.call("server_interact", target)


func _execute_throw(peer_id: int, released: bool) -> void:
	var player: CharacterBody3D = _peer_players.get(peer_id) as CharacterBody3D
	if is_instance_valid(player):
		player.call("server_throw", released)


func _execute_taunt(peer_id: int, hand_mode: int = -1, smoke_state: int = 0) -> void:
	if hand_mode not in [0, 1, 2, 3, 4] or (hand_mode < 3 and smoke_state != 0) or smoke_state < 0 or smoke_state > 3:
		return
	var player: CharacterBody3D = _peer_players.get(peer_id) as CharacterBody3D
	if is_instance_valid(player):
		player.call("server_taunt", hand_mode, smoke_state)


func _execute_cancel_taunt(peer_id: int) -> void:
	var player: CharacterBody3D = _peer_players.get(peer_id) as CharacterBody3D
	if is_instance_valid(player):
		player.call("server_cancel_taunt")


func _execute_player_input(
	peer_id: int, movement: Vector2, sprinting: bool, jumping: bool, yaw: float, pitch: float,
	aim_offset: Vector2, crouching: bool, interacting: bool, generation: int, pullback: float, aiming: bool
) -> void:
	if generation != round_generation or _restart_pending:
		return
	var player: CharacterBody3D = _peer_players.get(peer_id) as CharacterBody3D
	if not is_instance_valid(player) or not movement.is_finite() or not is_finite(yaw) or not is_finite(pitch):
		return
	var safe_movement: Vector2 = movement.limit_length(1.0)
	player.call(
		"set_server_input", safe_movement, sprinting, jumping,
		wrapf(yaw, -PI, PI), clampf(pitch, deg_to_rad(-85.0), deg_to_rad(85.0)),
		aim_offset, crouching, interacting, pullback, aiming
	)


func _execute_reset(peer_id: int) -> void:
	var player: CharacterBody3D = _peer_players.get(peer_id) as CharacterBody3D
	if is_instance_valid(player):
		player.call("server_reset_to_spawn")


@rpc("any_peer", "call_remote", "reliable")
func _register_player(avatar: int) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	print("[Multiplayer] Server received registration request from peer %d" % sender_id)
	if sender_id <= 1 or _peer_players.has(sender_id) or _peer_players.size() >= MAX_PLAYERS:
		return
	_sync_round_generation.rpc_id(sender_id, round_generation)
	for existing_peer_id: int in _peer_players.keys():
		if existing_peer_id != 1:
			var existing := _peer_players[existing_peer_id] as CharacterBody3D
			_spawn_player.rpc_id(sender_id, existing_peer_id, _spawn_index_for(existing_peer_id), existing.avatar_kind)
	_spawn_player.rpc(sender_id, _next_spawn_index(), PlayerSettings.normalize_avatar(avatar))


@rpc("authority", "call_local", "reliable")
func _spawn_player(peer_id: int, spawn_index: int, avatar: int) -> void:
	if _peer_players.has(peer_id) or player_scene == null:
		return
	print("[Multiplayer] Spawning Player_%d at spawn_index %d (local unique id=%d)" % [peer_id, spawn_index, multiplayer.get_unique_id()])
	var player: CharacterBody3D = player_scene.instantiate() as CharacterBody3D
	player.name = "Player_%s" % peer_id
	player.set_multiplayer_authority(1)
	player.owner_peer_id = peer_id
	player.avatar_kind = avatar
	add_child(player, true)
	player.call("configure_network_owner", peer_id)
	player.global_transform = _spawn_transform(spawn_index)
	_attach_transform_synchronizer(player)
	_peer_players[peer_id] = player
	_set_status("Connected players: %s/%s" % [_peer_players.size(), MAX_PLAYERS])


@rpc("authority", "call_local", "reliable")
func _remove_player_everywhere(peer_id: int) -> void:
	_remove_player(peer_id)


func _remove_player(peer_id: int) -> void:
	var player := _peer_players.get(peer_id) as CharacterBody3D
	if multiplayer.is_server() and is_instance_valid(player):
		return_pocket_cash(player)
	_peer_players.erase(peer_id)
	if is_instance_valid(player) and player != _host_player:
		if multiplayer.is_server():
			for stand in _weapon_stands:
				if is_instance_valid(stand) and stand.is_inside_tree():
					stand.return_from(player)
		player.queue_free()


func _next_spawn_index() -> int:
	return _peer_players.size() % maxi(1, spawn_paths.size())


func return_pocket_cash(actor: CharacterBody3D) -> void:
	if not multiplayer.is_server() or not is_instance_valid(actor):
		return
	for cash: Node in $Props/MoneyDisplay.get_children():
		if cash is LooseCashPickup and cash.is_inside_tree():
			cash.return_from(actor.owner_peer_id)
	actor.pocket_cash = 0


func _spawn_index_for(peer_id: int) -> int:
	var ids: Array = _peer_players.keys()
	ids.sort()
	return ids.find(peer_id) % maxi(1, spawn_paths.size())


func _spawn_transform(index: int) -> Transform3D:
	if spawn_paths.is_empty():
		return _host_player.global_transform.translated(Vector3(index * 0.8, 0.0, 0.0))
	var marker: Node3D = get_node_or_null(spawn_paths[index % spawn_paths.size()]) as Node3D
	return marker.global_transform if marker != null else _host_player.global_transform


func _attach_transform_synchronizer(player: CharacterBody3D, _peer_id: int = 1) -> void:
	if player.has_node("NetworkTransform"):
		return
	var synchronizer := MultiplayerSynchronizer.new()
	synchronizer.name = "NetworkTransform"
	synchronizer.root_path = NodePath("..")
	var configuration := SceneReplicationConfig.new()
	configuration.add_property(NodePath(".:position"))
	configuration.add_property(NodePath(".:rotation"))
	configuration.add_property(NodePath("Camera3D:rotation"))
	configuration.add_property(NodePath(".:pistol_aim_offset"))
	configuration.add_property(NodePath(".:weapon_pullback"))
	for path: NodePath in [
		NodePath(".:pistol_drawn"), NodePath(".:locomotion_animation"),
		NodePath(".:equipped_weapon_kind"), NodePath(".:rifle_modules"), NodePath(".:beretta_modules"), NodePath(".:glock_modules"),
		NodePath(".:m1911_modules"), NodePath(".:vector_modules"), NodePath(".:mp5_modules"), NodePath(".:shotgun_action"),
		NodePath(".:shotgun_modules"), NodePath(".:aa12_action"), NodePath(".:aa12_modules"),
		NodePath(".:scar_l_action"), NodePath(".:ak103_action"),
		NodePath(".:is_crouching"),
		NodePath(".:pocket_cash"), NodePath(".:furniture_path"), NodePath(".:hand_loot_path"),
		NodePath(".:weapon_inventory_mask"), NodePath(".:revolver_ammo"), NodePath(".:joint_stock"), NodePath(".:cigar_stock"),
		NodePath(".:revolver_pose"),
		NodePath(".:weapon_reload_time"), NodePath(".:weapon_reload_empty"),
		NodePath(".:avatar_kind"), NodePath(".:robber_mask_on"),
		NodePath(".:robber_aiming"), NodePath(".:robber_fire_serial"),
		NodePath(".:preferred_smoke_kind"), NodePath(".:inventory_smoking"),
		NodePath(".:selected_weapon_slot"), NodePath(".:preferred_primary_kind"), NodePath(".:preferred_sidearm_kind"), NodePath(".:weapon_switch_phase"),
		NodePath(".:grenade_stock"), NodePath(".:grenade_kind"), NodePath(".:grenade_throw_phase")
	]:
		configuration.add_property(path)
		configuration.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	synchronizer.replication_config = configuration
	player.add_child(synchronizer)
	synchronizer.set_multiplayer_authority(1)


func _attach_world_synchronizer(
	target: Node,
	property_paths: Array[StringName],
	replication_mode: SceneReplicationConfig.ReplicationMode = SceneReplicationConfig.REPLICATION_MODE_ALWAYS
) -> void:
	if target == null or target.has_node("NetworkState"):
		return
	var synchronizer := MultiplayerSynchronizer.new()
	synchronizer.name = "NetworkState"
	synchronizer.root_path = NodePath("..")
	var configuration := SceneReplicationConfig.new()
	for property_path: StringName in property_paths:
		var path := NodePath(property_path)
		configuration.add_property(path)
		configuration.property_set_replication_mode(path, replication_mode)
	synchronizer.replication_config = configuration
	target.add_child(synchronizer)
	synchronizer.set_multiplayer_authority(1)


func _handle_session_ended(message: String) -> void:
	leave_session()
	_set_status(message)
	_menu.call("set_session_active", false, false)
	_show_session_menu()


func _set_status(message: String) -> void:
	_menu.call("set_status", message)


func _join_lobby_from_command_line() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_args()
	var connect_index: int = arguments.find("+connect_lobby")
	if connect_index >= 0 and connect_index + 1 < arguments.size():
		join_steam_lobby(int(arguments[connect_index + 1]))


func _process_command_line_args() -> bool:
	var args: PackedStringArray = OS.get_cmdline_args()
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	var all_args: Array[String] = []
	for a: String in args:
		all_args.append(a)
	for a: String in user_args:
		all_args.append(a)

	for i: int in range(all_args.size()):
		var arg: String = all_args[i]
		if arg == "--host" or arg == "--server":
			var port: int = DEFAULT_PORT
			if i + 1 < all_args.size() and all_args[i + 1].is_valid_int():
				port = int(all_args[i + 1])
			print("[Multiplayer] CLI requested host on port %d" % port)
			call_deferred("host_enet", port)
			return true
		elif arg == "--offline":
			print("[Multiplayer] CLI requested offline mode")
			call_deferred("play_offline")
			return true
		elif arg == "--connect" or arg == "--join":
			if i + 1 < all_args.size():
				var target: String = all_args[i + 1]
				var host: String = target
				var port: int = DEFAULT_PORT
				if ":" in target:
					var parts: PackedStringArray = target.split(":")
					host = parts[0]
					if parts.size() > 1 and parts[1].is_valid_int():
						port = int(parts[1])
				print("[Multiplayer] CLI requested connect to %s:%d" % [host, port])
				call_deferred("join_enet", host, port)
				return true
	return false
