extends SceneTree

var _failures: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene: PackedScene = load("res://scenes/greybox_test_room.tscn") as PackedScene
	_check(scene != null, "Network greybox scene loads")
	if scene == null:
		_finish()
		return
	var world: NetworkWorld = scene.instantiate() as NetworkWorld
	var player := world.get_node("TestPlayer") as CharacterBody3D
	player.ready.connect(func() -> void:
		_check(not world.is_node_ready() and not world.is_waiting_for_session_choice(),
			"Session choice is safe to query before the world menu is ready"))
	root.add_child(world)
	current_scene = world
	await process_frame
	_check(NetworkWorld.MAX_PLAYERS == 4, "Session capacity is four peers")
	_check(world.player_scene != null, "Remote player scene is configured")
	_check(world.spawn_paths.size() >= 2, "At least two player spawns are configured")
	_check(world.has_node("ConnectionMenu"), "Session menu is present")
	_check(not world.is_waiting_for_session_choice(), "First room starts playable in offline mode")
	var settings := root.get_node("SettingsMenu")
	settings.open_settings()
	settings._session_button.pressed.emit()
	_check(not settings.visible, "Opening the lobby closes settings")
	_check(world.is_waiting_for_session_choice(), "Lobby button opens the session menu")
	_check(world.has_node("TestPlayer/NetworkTransform"), "Host player transform replication is configured")
	_check(world.get_node("TestPlayer/NetworkTransform").get_multiplayer_authority() == 1, "Host owns player replication")
	_check(world.has_node("Props/Safe/NetworkState"), "Safe transform replication is configured")
	var safe_sync := world.get_node("Props/Safe/NetworkState") as MultiplayerSynchronizer
	_check(safe_sync.replication_config.has_property(NodePath(".:opening_time")),
		"Safe opening time is replicated by the host")
	_check(world.has_node("Props/Brilliant/NetworkState"), "Loot transform replication is configured")
	var cash_sync := world.get_node("Props/CashPacking/NetworkState") as MultiplayerSynchronizer
	_check(cash_sync.replication_config.has_property(NodePath(".:sealed")) and
		cash_sync.replication_config.has_property(NodePath(".:stage_progress")),
		"Cash packing progress and completion are replicated")
	_check(world.has_node("Props/CashPacking/Duffel/NetworkState"), "Packed duffel transform is replicated")
	var pocket_sync := world.get_node("TestPlayer/NetworkTransform") as MultiplayerSynchronizer
	_check(pocket_sync.replication_config.has_property(NodePath(".:weapon_pullback")), "Observers receive the weapon pullback weight")
	_check(pocket_sync.replication_config.has_property(NodePath(".:pocket_cash")), "Pocket total is host-replicated")
	var note_sync := world.get_node("Props/MoneyDisplay/BanknoteSingle/NetworkState") as MultiplayerSynchronizer
	_check(note_sync.replication_config.has_property(NodePath(".:collector_peer_id")), "Loose-cash collection state is host-replicated")
	world.play_offline()
	_check(world.multiplayer.multiplayer_peer is OfflineMultiplayerPeer, "Offline fallback remains available")
	_check(not world.is_waiting_for_session_choice(), "Play offline enables gameplay input")
	world.queue_free()
	await process_frame
	_finish()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: %s" % message)
	else:
		_failures += 1
		push_error("FAIL: %s" % message)


func _finish() -> void:
	if _failures == 0:
		print("Network session smoke check: PASS")
		quit(0)
	else:
		print("Network session smoke check: %s FAILURES" % _failures)
		quit(1)
