extends SceneTree
## Run at --fixed-fps 60. Add -- --capture in Forward+ for visual checks.

const FLASHLIGHT := HK416Model.Module.FLASHLIGHT
const LASER := HK416Model.Module.LASER
const OTHER_MODULES := HK416Model.Module.REFLEX | HK416Model.Module.SUPPRESSOR
const REPORT := "res://reports/beretta-side-modules/"

var _failures := 0
var _capture := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		_failures += 1
		push_error(message)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _photo(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(REPORT + name + ".png") == OK, "Capture " + name)
	return image


func _pixel_at(image: Image, camera: Camera3D, point: Vector3) -> Vector2i:
	var viewport_size := camera.get_viewport().get_visible_rect().size
	return Vector2i(camera.unproject_position(point) * Vector2(image.get_size()) / viewport_size)


func _run() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	if _capture:
		root.size = Vector2i(1440, 810)
		root.scaling_3d_scale = 1.0
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT))
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var room := current_scene as NetworkWorld
	room.play_offline()
	var player := room.get_node(^"TestPlayer") as CharacterBody3D
	var camera := player.get_node(^"Camera3D") as Camera3D
	var pistol_mount := player.get_node(^"Camera3D/PistolMount") as PistolAim
	var pickup := room.get_node(^"Props/WeaponWall/PistolPickup") as PistolPickup
	var beretta := pickup.weapon as BerettaWeapon
	var action := beretta.pistol as ModularSidearmAction
	player.set_physics_process(false)
	player.position = Vector3(0, 0, 6)
	_check(pickup.interact(player) and beretta.get_module_mask() == 0, "Beretta starts with an empty underbarrel slot")
	player.server_set_weapon_module(HK416Model.Module.REFLEX, true)
	player.server_set_weapon_module(HK416Model.Module.SUPPRESSOR, true)
	var menu := preload("res://scenes/ui/weapon_modules.tscn").instantiate() as WeaponModulesMenu
	player.add_child(menu)
	menu.module_selected.connect(player._request_weapon_module)
	menu.visibility_changed.connect(func() -> void: pistol_mount.inspecting_weapon = menu.visible)
	menu.open(beretta, camera, room.get_node(^"HUD") as CanvasLayer)
	(menu.get_node(^"Overlay/Side") as Button).pressed.emit()
	var choices := menu.get_node(^"Overlay/Picker/Content/Options")
	var light_option := choices.get_child(1) as Button
	var laser_option := choices.get_child(2) as Button
	_check(not light_option.disabled and not laser_option.disabled, "The underbarrel menu offers both modules")

	var light := action.flashlight.get_node(^"Light") as SpotLight3D
	var body_light := player._body_original_pistol.flashlight.get_node(^"Light") as SpotLight3D
	var projector := action.laser.get_node(^"Projector") as RayCast3D
	var body_projector := player._body_original_pistol.laser.get_node(^"Projector") as RayCast3D
	var beam := projector.get_node(^"Beam") as MeshInstance3D
	var spot := projector.get_node(^"Spot") as MeshInstance3D
	light_option.pressed.emit()
	_check(beretta.get_module_mask() == (OTHER_MODULES | FLASHLIGHT) and action.ammo == 15,
		"Installing the flashlight keeps the optic, suppressor and loaded ammo")
	_check(light.is_visible_in_tree() and light.shadow_enabled and body_light.get_parent().is_visible_in_tree()
		and not body_light.is_visible_in_tree(), "The owner gets one shadow-casting light from the view weapon")
	_check(action.flashlight.get_parent().get_parent() == action.get_node(^"Model/Frame")
		and action.laser.get_parent() == action.flashlight.get_parent(), "Both modules mount to the frame")
	if _capture:
		await _frames(35)
		await _photo("flashlight-menu")
	laser_option.pressed.emit()
	_check(beretta.get_module_mask() == (OTHER_MODULES | LASER) and not light.is_visible_in_tree(),
		"Installing the laser switches off the flashlight and keeps the other slots")
	_check(projector.is_physics_processing() and not body_projector.is_physics_processing()
		and body_projector.get_parent().is_visible_in_tree(), "The owner gets one laser projection")
	menu.close()
	await _frames(35)
	player.position.y = 30.0
	await _frames(3)
	player.set_process(false)

	var target := _target(room, projector.global_transform.translated_local(Vector3(0, 0, -1.9)))
	await physics_frame
	await physics_frame
	_check(projector.get_collider() == target and beam.is_visible_in_tree() and spot.is_visible_in_tree()
		and beam.to_global(Vector3.UP * 0.5).distance_to(projector.get_collision_point()) < 0.01
		and spot.global_position.distance_to(projector.get_collision_point()) < 0.01,
		"The laser beam and glow stop on world cover")
	var first_hit := projector.get_collision_point()
	var camera_basis := camera.global_basis
	beretta.motion.rotate_y(0.13)
	await physics_frame
	await physics_frame
	_check(camera.global_basis.is_equal_approx(camera_basis) and projector.get_collider() == target
		and projector.get_collision_point().distance_to(first_hit) > 0.15
		and (-projector.global_basis.z).is_equal_approx(-action.muzzle.global_basis.z),
		"The laser follows the pistol independently of the camera")
	if _capture:
		var image := await _photo("laser-on-cover")
		var center := _pixel_at(image, camera, spot.global_position)
		var green := 0.0
		for x in range(center.x - 3, center.x + 4):
			for y in range(center.y - 3, center.y + 4):
				var pixel := image.get_pixel(x, y)
				green = maxf(green, pixel.g - maxf(pixel.r, pixel.b))
		_check(green > 0.07, "The laser spot is visible on the rendered surface (green contrast %.2f at %s)" % [green, center])
	beretta.motion.rotate_y(-0.13)
	var saved := beretta.capture_travel_state()
	player.server_set_weapon_module(LASER, false)
	_check(not projector.is_physics_processing() and not beam.visible and not spot.visible
		and beretta.get_module_mask() == OTHER_MODULES, "Removing the laser clears the beam and preserves the other slots")
	beretta.restore_travel_state(saved)
	_check(beretta.get_module_mask() == (OTHER_MODULES | LASER), "The laser is restored with the loadout")
	if _capture:
		player.server_set_weapon_module(LASER, false)
		await _frames(4)
		var unlit := await _photo("unlit-cover")
		player.server_set_weapon_module(FLASHLIGHT, true)
		await _frames(8)
		var lit := await _photo("flashlight-on-cover")
		var sample := _pixel_at(lit, camera, target.global_position + Vector3.UP * 0.08)
		_check(lit.get_pixelv(sample).v > unlit.get_pixelv(sample).v + 0.08,
			"The spotlight visibly illuminates the target")

	room.queue_free()
	await process_frame
	if _capture:
		await _studio()
	print("Beretta side modules smoke: ", "PASS" if _failures == 0 else "FAIL")
	quit(0 if _failures == 0 else 1)


func _target(room: Node, pose: Transform3D) -> StaticBody3D:
	var target := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 1.0, 0.045)
	collision.shape = box
	target.add_child(collision)
	var mesh := MeshInstance3D.new()
	var panel := BoxMesh.new()
	panel.size = box.size
	mesh.mesh = panel
	var gray := StandardMaterial3D.new()
	gray.albedo_color = Color("#48505a")
	gray.roughness = 0.93
	mesh.material_override = gray
	target.add_child(mesh)
	room.add_child(target)
	target.global_transform = pose
	return target


func _studio() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var action := preload("res://assets/weapons/beretta_92fs/beretta_action.tscn").instantiate() as ModularSidearmAction
	stage.add_child(action)
	var camera := Camera3D.new()
	var env := preload("res://lighting/studio_environment.tres").duplicate() as Environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#a4adb6")
	camera.environment = env
	camera.near = 0.005
	camera.fov = 52.0
	stage.add_child(camera)
	camera.make_current()
	for offset: Vector3 in [Vector3(-0.65, 1.4, -1.5), Vector3(0.8, 0.1, -0.7)]:
		var lamp := DirectionalLight3D.new()
		stage.add_child(lamp)
		lamp.light_energy = 1.15
		lamp.look_at_from_position(offset, Vector3.ZERO)
	var center := Vector3(0, 0.034, -0.052)
	camera.look_at_from_position(center + Vector3(-0.172, 0.05, -0.14), center)
	action.set_modules(FLASHLIGHT)
	(action.flashlight.get_node(^"Light") as SpotLight3D).hide()
	await _frames(5)
	await _photo("beretta-flashlight")
	action.set_modules(LASER)
	var projector := action.laser.get_node(^"Projector") as RayCast3D
	projector.set_physics_process(false)
	await _frames(5)
	await _photo("beretta-laser")
	stage.queue_free()
