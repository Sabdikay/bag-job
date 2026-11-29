extends SceneTree
## Run in a window to verify capture/input, or headless for scene wiring.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path: String in ["res://scenes/main.tscn", "res://scenes/greybox_test_room.tscn"]:
		assert(change_scene_to_file(path) == OK)
		await scene_changed
		for frame: int in 10:
			await physics_frame
		var world := current_scene as NetworkWorld
		assert(world != null and not world.is_waiting_for_session_choice(), "Room starts with an active session controller")
		var player := world.get_node("TestPlayer") as CharacterBody3D
		assert(player._is_local_player and player.camera.current, "Local playable character owns the camera")
		assert(world.get_node("Props/WeaponWall/PistolPickup").interact(player), "Weapon interaction works without travelling")
		# Let the pistol rigs finish sampling their rest poses before switching scenes.
		await process_frame
		await process_frame
		if DisplayServer.get_name() != "headless":
			# Editor/desktop focus may release capture; the normal recapture click
			# must work without selecting a different map.
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = true
				click.position = root.size / 2
				Input.parse_input_event(click)
				for frame: int in 4:
					await process_frame
			assert(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Click recaptures room input")
			var before := player.global_position
			var key := InputEventKey.new()
			key.physical_keycode = KEY_W
			key.keycode = KEY_W
			key.pressed = true
			Input.parse_input_event(key)
			for frame: int in 24:
				await physics_frame
			key.pressed = false
			Input.parse_input_event(key)
			assert(player.global_position.distance_to(before) > 0.5, "Keyboard movement reaches the player")
			# Stow the pistol so free-aim does not absorb the camera turn.
			player.unequip_pistol(player._pistol)
			var yaw: float = player._look_yaw
			var motion := InputEventMouseMotion.new()
			motion.position = root.size / 2
			motion.global_position = motion.position
			motion.relative = Vector2(30, 0)
			Input.parse_input_event(motion)
			for frame: int in 4:
				await process_frame
			assert(absf(player._look_yaw - yaw) > 0.01, "Mouse look reaches the player")
		print("PASS: playable entry " + path)
	print("Room entry smoke: PASS")
	quit()
