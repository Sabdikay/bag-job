extends SceneTree
## Run in Forward+ to exercise the renderer. Headless also checks transition order.

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var player := (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
	world.add_child(player)
	player.set_physics_process(false)
	var stand := (load("res://scenes/objects/glock_stand.tscn") as PackedScene).instantiate() as PistolPickup
	stand.position = Vector3(1.5, 0.4, -2.0)
	world.add_child(stand)
	var weapon := stand.weapon
	var mesh := weapon.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var world_layers := mesh.layers
	var world_shadows := mesh.cast_shadow
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(1, 3, -1)
	lamp.omni_range = 9.0
	lamp.light_size = 0.3
	lamp.shadow_enabled = true
	lamp.light_cull_mask = world_layers
	world.add_child(lamp)

	for cycle: int in 3:
		_check(stand.interact(player, false), "Weapon can be equipped from the stand")
		await _settle_view()
		_check(weapon.is_visible_in_tree() and mesh.layers == PlayerViewLayers.FIRST_PERSON
			and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"Drawn weapon uses the first-person render layer")
		var hide_order: Array[bool] = []
		weapon.visibility_changed.connect(func() -> void:
			hide_order.append(not weapon.is_visible_in_tree() and mesh.layers == PlayerViewLayers.FIRST_PERSON),
			CONNECT_ONE_SHOT)
		stand.reset_pickup()
		_check(hide_order == [true], "Weapon is hidden before its render layer changes")
		await _settle_view()
		_check(not stand.taken and weapon.get_parent() == stand and weapon.is_visible_in_tree()
			and mesh.layers == world_layers and mesh.cast_shadow == world_shadows,
			"Weapon returns visibly to the stand with its original layers and shadows")

	world.queue_free()
	await process_frame
	print("Weapon shadow transition smoke: %d failures" % _failures)
	quit(1 if _failures else 0)


func _settle_view() -> void:
	for frame: int in 3:
		if RenderingServer.get_current_rendering_method() == "forward_plus" and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
		else:
			await process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
