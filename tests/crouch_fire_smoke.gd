extends SceneTree
## Godot 4.7.2 --headless --path . --fixed-fps 60 --script res://tests/crouch_fire_smoke.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var room := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(room)
	current_scene = room
	room.play_offline()
	var player := room.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	var stand := room.get_node("Props/WeaponWall/PistolPickup") as PistolPickup
	player.equip_pistol(stand.weapon)
	var gun: PistolWeapon = player._pistol
	gun.shot_audio.stream = null
	player._set_crouching(true)
	Input.action_press(&"crouch")
	var crouch_key := InputMap.action_get_events(&"crouch")[0] as InputEventKey
	assert(crouch_key.physical_keycode == KEY_C, "C is the hold-to-crouch key")
	assert(InputMap.action_get_events(&"shoot").size() == 1, "Shoot has only the left mouse binding")
	var controls := room.get_node("HUD/Overlay/Controls") as Label
	assert("C  Crouch" in controls.text and not "CTRL  Crouch" in controls.text, "The visible controls show C")
	for frame: int in 30:
		await process_frame
	var before: int = gun.pistol.ammo
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	assert(not player._is_fire_click(click), "Right click is reserved for aim while crouched")
	click.button_index = MOUSE_BUTTON_LEFT
	assert(player._is_fire_click(click), "Left click is the crouched fire button")
	player._handle_captured_fire_press()
	for frame: int in 30:
		await process_frame
	assert(gun.pistol.ammo == before - 1, "Left click fires the crouched pistol")
	player._handle_fire_release()
	for frame: int in 20:
		await process_frame
	assert(gun.pistol.ammo == before - 1, "Releasing the button does not fire a second shot")
	Input.action_release(&"crouch")
	print("Crouch fire smoke: PASS")
	quit(0)
