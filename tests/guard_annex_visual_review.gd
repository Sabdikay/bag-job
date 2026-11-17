extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	for frame in range(20):
		await process_frame
	world.play_offline()
	var player := world.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	player.set("_health", 10000.0)
	var camera := Camera3D.new()
	world.add_child(camera)
	var views: Array[Vector3] = [Vector3(8, 1.7, -3), Vector3(16, 1.7, -3)]
	for index in views.size():
		camera.global_position = views[index]
		camera.look_at(Vector3(12.2, 1.5, -3))
		camera.current = true
		for frame in range(3):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/bag-annex-%d.png" % index)
	world.queue_free()
	await process_frame
	quit()
