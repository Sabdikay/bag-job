extends SceneTree
var lab: Node3D
var frame_count: int = 0
var elapsed: float = 0.0
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	lab = load("res://scenes/guard_combat_lab.tscn").instantiate()
	root.add_child(lab)
	current_scene = lab
	await process_frame
	lab.player.set_physics_process(false)
	lab.player.position = Vector3(-5, 0, -2)
	lab.player.set("_health", 100000.0)
	var camera := Camera3D.new()
	lab.add_child(camera)
	camera.position = Vector3(-2, 1.8, -4)
	camera.fov = 45.0
	camera.look_at(Vector3(-5, 1, -7))
	camera.current = true
	for frame in range(90):
		await process_frame
		camera.current = true
		lab.guards[0].global_position = Vector3(-5, 0, -7)
		lab.guards[0].rotation = Vector3.ZERO
		lab.guards[0].is_crouching = true
		lab.guards[0].get("_body_aim").set("crouch_weight", 1.0)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/bag-guard-visual.png")
	print("VISUAL FPS ", Engine.get_frames_per_second())
	quit()
