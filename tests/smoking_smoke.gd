extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/smoking_smoke.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(world)
	current_scene = world
	world.play_offline()
	var settings: Node = root.get_node("GameSettings")
	var original_selection: int = settings.taunt_hands
	var menu := root.get_node("SettingsMenu")
	assert(menu._hands_option.get_item_index(3) >= 0 and menu._hands_option.get_item_index(4) >= 0, "Both smoking choices appear in settings")
	var player := world.get_node("TestPlayer") as CharacterBody3D
	var visual: SmokingVisual = player._smoking_visual
	assert(visual != null)
	var f := InputEventKey.new()
	f.physical_keycode = settings.taunt_key as Key
	f.keycode = settings.taunt_key as Key
	f.pressed = true
	settings.taunt_hands = 3
	player._unhandled_input(f)
	assert(player._smoke_state == SmokingVisual.MOUTH and visual._mouth.visible, "First F puts the joint in the mouth")
	assert(visual._mouth.smoke.emitting and visual._view.visible, "Joint smoke and first-person mouth prop appear")
	player._last_smoke_tap_ms = -1000
	player._unhandled_input(f)
	assert(player._smoke_state == SmokingVisual.HAND and visual._hand.visible, "Next F removes the joint to the hand")
	player._unhandled_input(f)
	player._unhandled_input(f)
	assert(player._smoke_state == SmokingVisual.PINNED and visual._mouth.visible, "Double F leaves the joint in the mouth")
	var stand := world.get_node("Props/PistolStand") as PistolPickup
	player.equip_pistol(stand.weapon)
	var gun: PistolWeapon = player._pistol
	gun.shot_audio.stream = null
	var ammo: int = gun.pistol.ammo
	gun.pull_trigger()
	for frame: int in 30:
		await process_frame
	gun.release_trigger()
	assert(gun.pistol.ammo == ammo - 1 and visual._mouth.visible, "Player fires while the joint remains in the mouth")
	settings.taunt_hands = 4
	player._unhandled_input(f)
	assert(player._smoke_kind == 4 and visual._mouth.visible and visual._mouth.kind == 1, "F selects the cigar asset")
	player.restart_for_round(player.global_transform)
	assert(player._smoke_state == SmokingVisual.OFF and not visual._mouth.visible, "Restart clears the smoking prop")
	settings.taunt_hands = original_selection
	print("Smoking smoke: PASS")
	quit(0)
