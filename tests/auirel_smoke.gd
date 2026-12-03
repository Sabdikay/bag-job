extends SceneTree
## Run with Godot --headless --path . --script res://tests/auirel_smoke.gd

const TEST_ROOM := "res://scenes/greybox_test_room.tscn"
const AUIREL := "res://scenes/levels/auirel.tscn"
const THROW_POINT := Vector3(-7.4, 0.184, -2.475)
var _failures: int = 0


func _check_city_graphics(level: Node3D) -> void:
	var settings := root.get_node("GameSettings")
	var old_quality: int = settings.shadow_quality
	var old_secondary: bool = settings.secondary_shadows_enabled
	var sun := level.get_node("AfternoonSun") as DirectionalLight3D
	var light := level.get_node("InteriorLights/PendantWestEntry") as Light3D
	var unshadowed_light := level.get_node("InteriorLights/WestWindow") as Light3D
	var probe := level.get_node("ShowroomReflections") as ReflectionProbe
	settings.shadow_quality = 1
	settings.secondary_shadows_enabled = false
	settings.graphics_settings_changed.emit()
	_check(sun.shadow_enabled and sun.directional_shadow_max_distance < 126.0
		and light.visible and not light.shadow_enabled and not probe.enable_shadows,
		"Low graphics reduces Auirel shadow passes while keeping the interior lit")
	settings.shadow_quality = 3
	settings.secondary_shadows_enabled = true
	settings.graphics_settings_changed.emit()
	_check(is_equal_approx(sun.directional_shadow_max_distance, 126.0)
		and light.shadow_enabled and not unshadowed_light.shadow_enabled and probe.enable_shadows,
		"High graphics restores the authored Auirel shadows")
	settings.shadow_quality = old_quality
	settings.secondary_shadows_enabled = old_secondary
	settings.graphics_settings_changed.emit()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(40.0).timeout.connect(func() -> void:
		push_error("Auirel smoke check timed out")
		quit(1))
	_check(change_scene_to_file(TEST_ROOM) == OK, "Test Room loads")
	await scene_changed
	(current_scene as NetworkWorld).play_offline()
	var settings := root.get_node("SettingsMenu") as CanvasLayer
	settings.call("open_settings")
	var button := settings.get_node("%TravelButton") as Button
	var loading := settings.get_node("LoadingOverlay") as Control
	_check(button.visible and not button.disabled, "Test Room exposes the Auirel button")
	button.pressed.emit()
	_check(paused and loading.visible, "Travel shows a loading screen")
	await scene_changed
	var level := current_scene as Node3D
	var population := level.get_node("Population")
	var dispatch := level.get_node("PoliceDispatch") as AuirelPoliceDispatch
	_check(paused and loading.is_visible_in_tree() and not population.ready_to_live,
		"Loading stays visible after the scene enters while the population is preparing")
	while loading.visible:
		await process_frame
	_check(current_scene.scene_file_path == AUIREL and not paused and not settings.visible,
		"Travel loads the playable district")
	_check(population.ready_to_live and population.actors.size() == 18 and dispatch.units.size() == 2,
		"All ambient NPCs and both patrols are ready when loading closes")
	var player := level.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	await _frames(3)
	_check_city_graphics(level)

	var music := level.get_node("BackgroundMusic") as AudioStreamPlayer
	_check(music.playing and music.stream is AudioStreamOggVorbis and music.stream.loop
		and music.bus == &"Music", "Auirel starts the looping music through the Music bus")
	var music_reference: WeakRef = weakref(music)

	_check_scale(level, player)
	_check_outer_blocks(level)
	await _check_mirror(level, player)
	await _check_surveillance(level, player)
	await _check_interior_doors(level, player)
	_check_store_layout(level, player)
	await _check_furniture_contact(level, player)
	await _check_entrance_staff(level)
	_check_player_boundaries(level, player)
	await _check_storefront(level, player)
	await _check_doors(level, player)
	await _check_jewelry(level, player)
	await _check_moving_furniture(level, player)
	# Responding officers can open the doors used as fixed targets in this check.
	population.gunfire_reported.disconnect(dispatch.report)
	await _check_shooting_glass(level, player)
	population.gunfire_reported.connect(dispatch.report)

	settings.call("open_settings")
	_check(button.visible and button.text == "Вернуться в Test Room", "Auirel exposes the return button")
	button.pressed.emit()
	await scene_changed
	for index in 3:
		await process_frame
	_check(current_scene.scene_file_path == TEST_ROOM and not paused and not settings.visible,
		"Return loads the original room and resumes the game")
	_check(music_reference.get_ref() == null, "Leaving Auirel removes its music player")
	print("Auirel smoke check: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_mirror(level: Node3D, player: CharacterBody3D) -> void:
	var mirror := level.get_node("RestroomMirror") as MeshInstance3D
	var view := mirror.get_node("Reflection") as SubViewport
	var camera := view.get_camera_3d()
	var viewer := player.get_node("Camera3D") as Camera3D
	var head := player.find_child("CH_Head", true, false) as MeshInstance3D
	_check((camera.cull_mask & head.layers) != 0 and (viewer.cull_mask & head.layers) == 0
		and (camera.cull_mask & (PlayerViewLayers.FIRST_PERSON | mirror.layers)) == 0,
		"The mirror shows the player's head and excludes first-person models and the mirror surface")
	var start := player.position
	for shift: float in [0.0, 1.15]:
		player.position = Vector3(13.0, 0.161, -11.2 + shift)
		await process_frame
		await process_frame
		var eye := mirror.to_local(viewer.get_camera_transform().origin)
		var reflected := mirror.to_local(camera.global_position)
		_check(reflected.is_equal_approx(Vector3(eye.x, eye.y, -eye.z))
			and is_equal_approx(camera.near, eye.z)
			and camera.frustum_offset.is_equal_approx(Vector2(eye.x, -eye.y)),
			"The reflected eye and clipping plane follow the viewer")
	player.position = start


func _check_scale(level: Node3D, player: CharacterBody3D) -> void:
	var road := level.get_node("WorldCollision/Road_slab") as CollisionShape3D
	var shop := level.get_node("WorldCollision/ShopFinishedFloor") as CollisionShape3D
	var checkout := level.get_node("Furniture/Showroom/CashWrap") as AuirelMovableFurniture
	var glass := level.get_node("Furniture/Showroom/WestRingIsland/GlassCollision") as CollisionShape3D
	var capsule := player.get_node("CollisionShape3D") as CollisionShape3D
	_check((road.shape as BoxShape3D).size.is_equal_approx(Vector3(289.8, 0.504, 249.6)),
		"One continuous ground collider covers the original district and both outer streets")
	var shop_slab := shop.shape as BoxShape3D
	_check(is_equal_approx(shop_slab.size.x, 31.392) and is_equal_approx(shop_slab.size.z, 20.646)
		and is_equal_approx(shop.position.y + shop_slab.size.y * 0.5, 0.1608),
		"Shop floor collision matches the visible footprint and tile elevation")
	_check(checkout.global_basis.get_scale().is_equal_approx(Vector3.ONE),
		"Checkout keeps its original model scale")
	_check(is_equal_approx((glass.shape as BoxShape3D).size.x, 2.674),
		"Display case keeps its original width")
	_check(is_equal_approx((capsule.shape as CapsuleShape3D).height, 1.8),
		"Player retains the original height")
	var desk := level.get_node("Furniture/Office/SecondWorkDesk") as AuirelMovableFurniture
	var desk_model := desk.get_node("Model") as Node3D
	var desk_mesh := desk_model.get_child(0) as MeshInstance3D
	var desk_shape := desk.get_node("Collision") as CollisionShape3D
	var desk_bounds := desk_model.transform * desk_mesh.transform * desk_mesh.get_aabb()
	_check(desk.scale.is_equal_approx(Vector3.ONE) and desk_model.scale.is_equal_approx(Vector3.ONE * 1.1)
		and (desk_shape.shape as BoxShape3D).size.is_equal_approx(desk_bounds.size),
		"Larger office furniture has a matching collision shape on an unscaled body")
	var safe := level.get_node("Furniture/ManagerOffice/Safe") as OpenableSafe
	var back := safe.get_node("BackWallCollision") as CollisionShape3D
	var back_size := (back.shape as BoxShape3D).size
	var wall := level.get_node("WorldCollision/Rear_wall_west_001") as CollisionShape3D
	var wall_face := wall.global_position.z + (wall.shape as BoxShape3D).size.z * 0.5
	var gap := back.global_position.z - back_size.z * 0.5 - wall_face
	_check(is_equal_approx(back_size.z, 0.108) and absf(gap - 0.03) < 0.001,
		"Compact safe keeps its size and sits 3 cm from the rear wall")
	var ground := level.get_world_3d().direct_space_state
	for center_z: float in [-0.81, 9.99]:
		var ramp_point := Vector3(-38.79, 0.072, center_z)
		var ray := PhysicsRayQueryParameters3D.create(ramp_point + Vector3.UP, ramp_point + Vector3.DOWN)
		var hit := ground.intersect_ray(ray)
		_check(not hit.is_empty() and absf((hit.position as Vector3).y - ramp_point.y) < 0.002,
			"Crosswalk curb has a continuous ramp from the road")


func _check_outer_blocks(level: Node3D) -> void:
	var space := level.get_world_3d().direct_space_state
	var ground := PhysicsRayQueryParameters3D.new()
	ground.collision_mask = 1
	var car := level.get_node("Vehicles/ParkedCar") as StreetCar
	var outer_collision := level.get_node("OuterBlocks/Collision") as StaticBody3D
	for street_z: float in [-56.1, 49.8]:
		var north := street_z < 0.0
		var join_z := -48.6 if north else 41.4
		for x: float in [-51.5, 43.2]:
			for z: float in [join_z - 0.15, join_z + 0.15, street_z]:
				ground.from = Vector3(x, 0.5, z)
				ground.to = Vector3(x, -0.5, z)
				var hit := space.intersect_ray(ground)
				_check(not hit.is_empty() and absf((hit.position as Vector3).y) < 0.002
					and car.driving_bounds.has_point(Vector2(x, z)),
					"Each side road joins the outer street at road height within driving bounds")
		ground.from = Vector3(0, 1.0, street_z)
		ground.to = Vector3(0, -0.5, street_z)
		var road_hit := space.intersect_ray(ground)
		_check(not road_hit.is_empty() and absf((road_hit.position as Vector3).y) < 0.002,
			"The outer street stays clear between the side roads")
		ground.from = Vector3(-36, 1.0, -51.24 if north else 44.94)
		ground.to = ground.from - Vector3.UP * 1.5
		var ramp_hit := space.intersect_ray(ground)
		_check(ramp_hit.get("collider") == outer_collision and absf((ramp_hit.position as Vector3).y - 0.072) < 0.002,
			"The outer crosswalk ramps smoothly to sidewalk height")
		ground.from = Vector3(0, 1.5, -63.0 if north else 57.0)
		ground.to = Vector3(0, 1.5, -69.0 if north else 63.0)
		var house_hit := space.intersect_ray(ground)
		_check(house_hit.get("collider") == outer_collision
			and is_equal_approx((house_hit.position as Vector3).z, -65.8 if north else 59.5),
			"The residential facade across the outer street has solid collision")
		for x: float in [-75.0, 72.0]:
			ground.from = Vector3(x, 1.5, street_z)
			ground.to = Vector3(x, 1.5, -70.0 if north else 65.0)
			var terrace_hit := space.intersect_ray(ground)
			_check(terrace_hit.get("collider") == outer_collision
				and is_equal_approx((terrace_hit.position as Vector3).z, -66.0 if north else 59.4),
				"The new building row aligns its collision to the street-facing facade")
		for x: float in [-132.0, 133.0]:
			ground.from = Vector3(x, 0.5, street_z)
			ground.to = ground.from - Vector3.UP
			var extension := space.intersect_ray(ground)
			_check(not extension.is_empty() and absf((extension.position as Vector3).y) < 0.002
				and car.driving_bounds.has_point(Vector2(x, street_z)),
				"The cross street continues past the original west and east edges")
			ground.from = Vector3(x, 0.5, street_z)
			ground.to = Vector3(signf(x) * 146.0, 0.5, street_z)
			_check(space.intersect_ray(ground).get("collider") == outer_collision,
				"A roadwork barrier keeps vehicles on the playable west or east extension")
		var far_z := -113.0 if north else 106.0
		for x: float in [-51.5, 43.2]:
			ground.from = Vector3(x, 0.5, far_z)
			ground.to = ground.from - Vector3.UP
			var extension := space.intersect_ray(ground)
			_check(not extension.is_empty() and absf((extension.position as Vector3).y) < 0.002
				and car.driving_bounds.has_point(Vector2(x, far_z)),
				"The side road continues through the intersection toward the next block")
			ground.from = Vector3(x, 0.5, far_z)
			ground.to = Vector3(x, 0.5, -129.0 if north else 122.0)
			_check(space.intersect_ray(ground).get("collider") == outer_collision,
				"A roadwork barrier keeps vehicles on the playable north or south extension")


func _check_entrance_staff(level: Node3D) -> void:
	_check(not level.has_node("EntranceGuards"), "The population supplies the entrance staff without a duplicate guard group")
	var population := level.get_node("Population")
	if not population.ready_to_live:
		await population.population_ready
	var front := level.get_node("FrontDoors") as Node3D
	var left := front.get_node("LeftHinge") as Node3D
	var right := front.get_node("RightHinge") as Node3D
	var west := population.actors[&"bouncer2"] as AuirelAmbientActor
	var east := population.actors[&"bouncer"] as AuirelAmbientActor
	_check(west.global_position.x < left.global_position.x and east.global_position.x > right.global_position.x,
		"The bouncers flank the doorway and leave its center clear")
	for bouncer: AuirelAmbientActor in [west, east]:
		var body := bouncer.persona.get_node("CollisionBody") as StaticBody3D
		_check(front.to_local(bouncer.global_position).z > 0.3 and bouncer.collision_layer == 1
			and body.collision_layer == 0 and bouncer.persona.get_node_or_null("DamageHitboxes") is HumanoidHitboxController,
			"%s guards the entrance from outside with an active capsule and fitted hitboxes" % bouncer.name)


func _check_player_boundaries(level: Node3D, player: CharacterBody3D) -> void:
	var boundaries := level.get_node("PlayerBoundaries") as StaticBody3D
	var pedestrian := level.get_node("Population").actors[&"bouncer"] as AuirelAmbientActor
	var crossings := {
		"WestStreet": [Vector3(-44.1, 0.2, 4.65), Vector3.LEFT],
		"EastStreet": [Vector3(35.7, 0.2, 4.65), Vector3.RIGHT],
		"WestStreetNorthReturn": [Vector3(-43.2, 0.2, -6.05), Vector3.FORWARD],
		"WestStreetSouthReturn": [Vector3(-43.2, 0.2, 15.28), Vector3.BACK],
		"EastStreetNorthReturn": [Vector3(33.62, 0.2, -6.05), Vector3.FORWARD],
		"EastStreetSouthReturn": [Vector3(33.62, 0.2, 15.28), Vector3.BACK],
		"WestRearAlley": [Vector3(-16.69, 0.2, -39.2), Vector3.FORWARD],
		"EastRearAlley": [Vector3(17.515, 0.2, -39.85), Vector3.FORWARD],
	}
	for name: String in crossings:
		var pose := Transform3D(Basis.IDENTITY, crossings[name][0])
		var motion: Vector3 = crossings[name][1] * 1.8
		var hit := KinematicCollision3D.new()
		_check(player.test_move(pose, motion, hit) and hit.get_collider() == boundaries,
			"%s stops the player capsule" % name)
		_check(not pedestrian.test_move(pose, motion), "%s lets an NPC walk through" % name)


func _check_storefront(level: Node3D, player: CharacterBody3D) -> void:
	var windows := level.get_node("StorefrontWindows")
	var west := windows.get_node("WestOuter") as AuirelBreakableWindow
	var front := level.get_node("FrontDoors") as Node3D
	var sidelight := windows.get_node("WestSidelight/Collision") as CollisionShape3D
	_check(windows.get_child_count() == 5 and is_equal_approx((sidelight.shape as BoxShape3D).size.x, 0.396),
		"Five storefront panes have independent collision, including the narrow sidelight")
	var aim := Vector3(west.global_position.x + 0.65, 1.64, west.global_position.z)
	# Sweep above the sill and the window displays, so only the glass can stop the player.
	for pane: AuirelBreakableWindow in windows.get_children():
		if pane.pane_width < 1.0:
			continue
		for side: float in [-1.0, 1.0]:
			player.position = Vector3(pane.position.x + 0.65, 1.36, pane.position.z + side)
			var hit := player.move_and_collide(Vector3.FORWARD * side * 2.0)
			_check(hit != null and hit.get_collider() == pane, "%s blocks the player from either side" % pane.name)
	player.position = Vector3(aim.x, 0.184, west.global_position.z + 1.24)
	var space := level.get_world_3d().direct_space_state
	var private_bay := PhysicsRayQueryParameters3D.create(Vector3(12.2, 1.64, -6), Vector3(12.2, 1.64, -7.1))
	_check(space.intersect_ray(private_bay).get("collider") == level.get_node("WorldCollision"),
		"The restroom bay is solid at the storefront")
	var through_pane := PhysicsRayQueryParameters3D.create(aim + Vector3.BACK, aim + Vector3.FORWARD * 0.45)
	_check(space.intersect_ray(through_pane).get("collider") == west, "Intact storefront glass blocks the ray")
	_interact(player, west, aim)
	await _frames(2)
	_check(west.broken and not west.get_node("Pane").visible and space.intersect_ray(through_pane).is_empty(),
		"E shatters the visible pane and clears its collision")
	_check_break_sound(west)
	var mullion := PhysicsRayQueryParameters3D.create(
		through_pane.from - Vector3.RIGHT * 0.65, through_pane.to - Vector3.RIGHT * 0.65)
	_check(space.intersect_ray(mullion).get("collider") == level.get_node("WorldCollision"),
		"Storefront mullion remains solid after the pane breaks")
	_check(not windows.get_node("WestInner").broken, "Breaking a pane leaves the neighboring pane intact")
	var opening := Vector3(aim.x, 1.36, aim.z)
	_check_passage(player, opening + Vector3.BACK, opening + Vector3.FORWARD, "The player can cross the broken pane")
	player.position = front.global_position + Vector3(-0.564, 0.0232, 2.052)


func _check_doors(level: Node3D, player: CharacterBody3D) -> void:
	var front := level.get_node("FrontDoors") as AuirelRearDoors
	var back := level.get_node("Furniture/RearExitDoors") as AuirelRearDoors
	_check_hinge_hardware(front)
	_check_hinge_hardware(back)
	_check(front.open_fraction == 0.0 and back.open_fraction == 0.0, "Both entrances start closed")
	var approach := player.position
	var closed_hit := player.move_and_collide(Vector3.FORWARD * 3.18)
	_check(closed_hit != null and closed_hit.get_collider() == front.get_node("LeftHinge"),
		"The closed glass door stops the player")
	player.position = approach
	_interact(player, front.get_node("LeftHinge"), front.global_position + Vector3(-0.564, 1.45, 0))
	await _frames(50)
	_check(front.open_fraction == 1.0, "Front doors open against actual level collision")
	player.move_and_collide(Vector3(0, 0, -3.18))
	_check(player.position.z < front.position.z - 0.9, "Player capsule crosses from sidewalk into the showroom")
	var left := front.get_node("LeftHinge") as AuirelFrontDoorLeaf
	var hinge := left.get_node("MiddleHingeHardware") as MeshInstance3D
	_check(hinge.is_visible_in_tree() and hinge.mesh != null
		and is_equal_approx(hinge.global_position.x, left.global_position.x),
		"Visible hinge hardware stays centered on the door's swing axis")
	player.position = front.global_position + Vector3(-0.9, 0.025, -2.18)
	_interact(player, left, left.to_global(Vector3(0.78, 1.42, 0)))
	await _frames(50)
	_check(front.open_fraction == 0.0, "Front doors can close from the showroom")
	player.position = back.global_position + Vector3(0.54, 0.025, 1.64)
	_interact(player, back.get_node("RightHinge"), back.global_position + Vector3(0.54, 1.38, 0))
	await _frames(50)
	_check(back.open_fraction == 1.0, "Rear doors open against actual level collision")
	player.move_and_collide(Vector3(0, 0, -3.36))
	_check(player.position.z < back.global_position.z - 1.32, "Player capsule crosses the rear doorway")
	var leaf := back.get_node("RightHinge") as AnimatableBody3D
	player.position = back.global_position + Vector3(0.324, 0.025, -1.98)
	_interact(player, leaf, leaf.to_global(Vector3(-0.66, 1.464, 0)))
	await _frames(50)
	_check(back.open_fraction == 0.0, "Rear doors close from the yard")


func _check_interior_doors(level: Node3D, player: CharacterBody3D) -> void:
	var start := player.position
	var doors := level.get_node("InteriorDoors")
	_check(doors.get_child_count() == 8, "All room and stall entrances have doors")
	for door: AuirelRearDoors in doors.get_children():
		_check_hinge_hardware(door)
		var approach := door.to_global(Vector3(0, 0.0242, 1.55))
		var destination := door.to_global(Vector3(0, 0.0242, -1.55))
		player.position = approach
		_check(door.open_fraction == 0.0 and player.move_and_collide(destination - approach) != null,
			"%s is solid when closed" % door.name)
		player.position = approach
		var aim_x := -0.54 if door.has_node("RightHinge") else 0.14
		_interact(player, door.get_node("LeftHinge"), door.to_global(Vector3(aim_x, 1.38, 0)))
		await _frames(45)
		_check(is_equal_approx(door.open_fraction, 1.0), "%s opens fully with E" % door.name)
		_check_passage(player, approach, destination, "%s is passable when open" % door.name)

	var security := doors.get_node("Security") as AuirelRearDoors
	var hinge := security.get_node("LeftHinge") as AnimatableBody3D
	player.position = security.to_global(Vector3(0, 0.0242, -2.3))
	_interact(player, hinge, hinge.to_global(Vector3(0.8, 1.38, 0)))
	await _frames(45)
	_check(is_zero_approx(security.open_fraction), "The security door closes from inside the room")
	_interact(player, hinge, security.to_global(Vector3(0.14, 1.38, 0)))
	await _frames(45)
	_check(is_equal_approx(security.open_fraction, 1.0), "The security door opens from inside the room")
	player.position = start


func _check_hinge_hardware(door: Node3D) -> void:
	for hinge_name: String in ["LeftHinge", "RightHinge"]:
		var hinge := door.get_node_or_null(hinge_name) as Node3D
		if hinge == null:
			continue
		var lower := hinge.get_node_or_null("LowerHingeHardware") as Node3D
		var upper := hinge.get_node_or_null("UpperHingeHardware") as Node3D
		_check(lower != null and upper != null and lower.is_visible_in_tree() and upper.is_visible_in_tree()
			and Vector2(lower.position.x, lower.position.z).is_zero_approx()
			and Vector2(upper.position.x, upper.position.z).is_zero_approx(),
			"%s %s has visible hardware on its swing axis" % [door.name, hinge.name])


func _check_jewelry(level: Node3D, player: CharacterBody3D) -> void:
	var showroom := level.get_node("Furniture/Showroom")
	var rings := showroom.get_node("WestRingIsland") as AuirelDisplayCase
	var necklaces := showroom.get_node("SignatureCollection") as AuirelDisplayCase
	_check(_pickups(rings).is_empty() and not rings.broken, "Intact glass protects jewelry")
	var glass_shape := rings.get_node("GlassCollision") as CollisionShape3D
	player.global_position = rings.global_position + Vector3(0, 0.91, 1.32)
	var glass_hit := player.move_and_collide(Vector3.FORWARD * 1.32)
	_check(glass_hit != null and glass_hit.get_collider_shape() == glass_shape,
		"The player cannot pass through the display glass above the cabinet")
	player.position = rings.global_position + Vector3(0, 0.025, 1.12)
	_break_case(player, rings)
	await _frames(3)
	var ring_pickups := _pickups(rings)
	_check(ring_pickups.size() == 2, "Breaking the island exposes one pickup per tray")
	if ring_pickups.size() == 2:
		var bags := level.get_node("JewelryBags")
		_check(bags.get_child_count() == 0, "Breaking glass alone spawns no bags")
		_check(ring_pickups[0].quantity == 12 and ring_pickups[1].quantity == 12,
			"Each tray contains twelve rings")
		var floor_position := player.global_position
		player.global_position += Vector3.UP * 1.55
		_check(not ring_pickups[0].interact(player) and ring_pickups[0].visual.visible
			and level.get("rings") == 0 and bags.get_child_count() == 0,
			"The tray stays available if there is no nearby surface to spawn the bag")
		player.global_position = floor_position
		_interact(player, ring_pickups[0], ring_pickups[0].global_position)
		_check(ring_pickups[0].taken and not ring_pickups[0].visual.visible and level.get("rings") == 12,
			"E bags every ring on the aimed tray")
		_check(not ring_pickups[1].taken and ring_pickups[1].visual.visible,
			"Picking up a tray leaves the other tray's rings in place")
		_check(not ring_pickups[0].interact(player) and level.get("rings") == 12 and bags.get_child_count() == 1,
			"A tray can only be collected once")
		if bags.get_child_count() == 1 and bags.get_child(0) is JewelryDuffel:
			await _check_duffel(player, bags.get_child(0) as JewelryDuffel)
			_interact(player, ring_pickups[1], ring_pickups[1].global_position)
			_check(ring_pickups[1].taken and bags.get_child_count() == 2 and level.get("rings") == 24,
				"The second tray spawns its own bag")

	player.position = necklaces.global_position + Vector3(0, 0.025, 1.16)
	var resting_transform := necklaces.global_transform
	_break_case(player, necklaces)
	var stayed_still: bool = true
	for frame in 45:
		await physics_frame
		stayed_still = stayed_still and necklaces.global_transform.is_equal_approx(resting_transform)
	_check(stayed_still, "Breaking glass leaves the resting necklace cabinet still throughout the effect")
	var necklace_pickups := _pickups(necklaces)
	_check(necklace_pickups.size() == 3, "Breaking the signature case exposes three necklaces")
	if necklace_pickups.size() > 1:
		var pickup := necklace_pickups[1]
		var stand := pickup.visual.get_parent().get_parent().get_parent() as Node3D
		var bag_count := level.get_node("JewelryBags").get_child_count()
		_interact(player, pickup, pickup.global_position)
		_check(pickup.taken and not pickup.visual.visible and stand.is_visible_in_tree()
			and level.get("necklaces") == 1 and level.get_node("JewelryBags").get_child_count() == bag_count,
			"E pockets the necklace and leaves the cushion and bag count alone")
	var neighbor := showroom.get_node("EastSignatureDisplay") as AuirelDisplayCase
	_check(not neighbor.broken, "The adjoining case retains its own intact glass")


func _check_duffel(player: CharacterBody3D, bag: JewelryDuffel) -> void:
	_check(bag.ring_count == 12 and bag.global_position.distance_to(player.global_position) < 1.55,
		"One physical duffel spawns near the collector with the tray's twelve rings")
	var skeleton := bag.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	var midpoint := skeleton.find_bone("CarryFront_06")
	await _frames(55)
	_check(skeleton.get_bone_pose_position(midpoint).y < skeleton.get_bone_rest(midpoint).origin.y - 0.02,
		"A handle sags below its modeled pose at rest")
	var straps_at_rest := _strap_pose(skeleton)
	await _frames(30)
	_check(_strap_pose(skeleton) == straps_at_rest, "All strap bones stay still on the floor")

	var carrier := player.get_node("Camera3D/LootCarrier") as LootCarrier
	var camera := player.get_node("Camera3D") as Camera3D
	var mount := player.get_node("DuffelBackMount") as Marker3D
	var start_transform := player.global_transform
	_interact(player, bag, bag.global_position)
	_check(carrier.worn_duffel == bag and carrier.held_loot == null and bag.global_transform.is_equal_approx(mount.global_transform),
		"E mounts the duffel on the back")
	var back_offset := bag.position
	camera.rotate_x(0.5)
	await _frames(2)
	_check(bag.position.is_equal_approx(back_offset), "Looking up or down keeps the duffel on the torso")
	player.rotation.y += 0.65
	player.position.z += 0.24
	await _frames(3)
	_check(bag.global_transform.is_equal_approx(mount.global_transform),
		"The duffel follows the player's movement and facing")
	var standing_y := mount.position.y
	player.call("_set_crouching", true)
	await create_timer(1.0 / float(player.CROUCH_TRANSITION_SPEED)).timeout
	await _frames(3)
	_check(mount.position.y < standing_y - 0.30 and bag.global_transform.is_equal_approx(mount.global_transform),
		"The duffel lowers with the crouched torso")
	player.call("_set_crouching", false)
	player.global_transform = start_transform
	await _frames(12)
	player.call("server_interact", null)
	player.call("server_throw")
	_check(carrier.worn_duffel == bag, "E and the regular throw action leave the duffel on the back")
	camera.look_at(camera.global_position + Vector3.UP + Vector3.BACK)
	var pose_before_throw: Array[Vector3] = []
	for name_prefix: String in ["CarryFront", "CarryRear", "Shoulder"]:
		pose_before_throw.append(skeleton.get_bone_pose_position(skeleton.find_bone(name_prefix + "_06")))
	carrier.update_duffel_throw(0.25, true, true)
	_check(carrier.worn_duffel == bag and carrier.duffel_throw_progress > 0.0
		and carrier.duffel_throw_progress < 1.0, "Holding G charges the throw while the bag stays attached")
	carrier.update_duffel_throw(0.0, false, true)
	_check(carrier.duffel_throw_progress == 0.0 and carrier.worn_duffel == bag,
		"Releasing G early cancels the throw")
	carrier.update_duffel_throw(0.45, true, true)
	carrier.update_duffel_throw(0.3, true, true)
	_check(carrier.worn_duffel == null and bag.linear_velocity.length() > 2.0 and bag.global_position.z > player.global_position.z,
		"A full G charge launches the bag in the aim direction and clears the back mount")
	carrier.update_duffel_throw(0.0, false, true)
	var moved := [false, false, false]
	var anchored := true
	for tick: int in 35:
		await physics_frame
		for i: int in 3:
			var prefix: String = ["CarryFront", "CarryRear", "Shoulder"][i]
			var mid := skeleton.find_bone(prefix + "_06")
			var tip := skeleton.find_bone(prefix + "_00")
			moved[i] = moved[i] or skeleton.get_bone_pose_position(mid).distance_to(pose_before_throw[i]) > 0.01
			anchored = anchored and skeleton.get_bone_pose_position(tip).is_equal_approx(
				skeleton.get_bone_rest(tip).origin)
	_check(moved.all(func(value: bool) -> bool: return value) and anchored,
		"Both handles and the shoulder strap deform after throwing and stay attached")
	await _check_duffel_landing(bag)


func _check_duffel_landing(bag: JewelryDuffel) -> void:
	var space := bag.get_world_3d().direct_space_state
	var point := THROW_POINT
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.DOWN, 1, [bag.get_rid()])
	var floor_hit := space.intersect_ray(ray)
	_check(not floor_hit.is_empty(), "Landing check has a floor surface")
	if floor_hit.is_empty():
		return
	var hull := bag.get_node("Collision").shape as ConvexPolygonShape3D
	var drop_angles: Array[float] = [50.0, -90.0]
	for angle: float in drop_angles:
		var basis := Basis(Vector3.BACK, deg_to_rad(angle))
		var support := 0.0
		for vertex: Vector3 in hull.points:
			support = maxf(support, -(basis * vertex).y)
		bag.freeze = true
		bag.global_transform = Transform3D(basis, floor_hit.position + Vector3.UP * (support + 0.03))
		bag.linear_velocity = Vector3.ZERO
		bag.angular_velocity = Vector3.ZERO
		await physics_frame
		bag.freeze = false
		bag.sleeping = false
		await _frames(180)
		_check(absf(bag.global_basis.x.y) < 0.18 and bag.sleeping,
			"The duffel lands sideways and settles after a %.0f degree tip (tilt %.3f, sleeping %s)" % [
				angle, absf(bag.global_basis.x.y), bag.sleeping,
			])

	var side := Basis(Vector3.RIGHT, PI * 0.5)
	bag.freeze = true
	bag.global_transform = Transform3D(side, floor_hit.position + Vector3.UP * 0.19)
	bag.linear_velocity = Vector3.ZERO
	bag.angular_velocity = Vector3.ZERO
	await physics_frame
	bag.freeze = false
	bag.sleeping = false
	await _frames(90)
	_check(absf(bag.global_basis.y.y) < 0.20 and bag.sleeping,
		"A bag that lands on its side stays on that side")


func _strap_pose(skeleton: Skeleton3D) -> Array[Transform3D]:
	var pose: Array[Transform3D] = []
	for i: int in skeleton.get_bone_count():
		pose.append(skeleton.get_bone_pose(i))
	return pose


func _check_store_layout(level: Node3D, player: CharacterBody3D) -> void:
	var showroom := level.get_node("Furniture/Showroom") as Node3D
	var case_count: int = 0
	for child: Node in showroom.get_children():
		if child is AuirelDisplayCase:
			case_count += 1
	_check(case_count == 30, "Expected 30 separately movable display cases, found %d" % case_count)
	for side: String in ["West", "East"]:
		var outer := side + "FrontOuterRings"
		var inner := side + "RingIsland"
		var rear_outer := side + "RearOuterRings"
		var rear_inner := side + "RearInnerRings"
		var front_row: Array[String] = [outer, inner]
		var rear_row: Array[String] = [rear_outer, rear_inner]
		if side == "East":
			front_row.reverse()
			rear_row.reverse()
		_check_case_row(showroom, front_row, Vector3.AXIS_X)
		_check_case_row(showroom, rear_row, Vector3.AXIS_X)
		_check_case_row(showroom, [rear_outer, side + "OuterDisplay", side + "EntryDisplay", outer], Vector3.AXIS_Z)
		var end_bounds := _case_bounds(showroom.get_node(side + "EntryDisplay"))
		var front_bounds := _case_bounds(showroom.get_node(outer))
		var edge := end_bounds.position.x - front_bounds.position.x if side == "West" else end_bounds.end.x - front_bounds.end.x
		_check(absf(edge) < 0.03, "%s necklace cases join the ring rows at the outer edge" % side)
		for name_suffix: String in ["FrontOuterRings", "RingIsland", "RearOuterRings", "RearInnerRings"]:
			_check(showroom.get_node(side + name_suffix).find_children("Slots", "Node3D", true, false).size() == 2,
				"Both horizontal arms have stocked ring trays")
	_check_case_row(showroom, ["WestWindowDisplay", "WestInnerWindowDisplay"], Vector3.AXIS_X)
	_check_case_row(showroom, ["EastInnerWindowDisplay", "EastWindowDisplay"], Vector3.AXIS_X)
	_check_case_row(showroom, ["WestSignatureDisplay", "SignatureCollection", "EastSignatureDisplay"], Vector3.AXIS_X)
	_check_case_row(showroom, ["StaffCorridorRingDisplay", "StaffDoorRingDisplay"], Vector3.AXIS_X)
	for case_name: String in ["WestWindowNecklaceDisplay", "WestRearNecklaceDisplay"]:
		var display := showroom.get_node(case_name) as AuirelDisplayCase
		_check(display.find_children("Necklace", "Node3D", true, false).size() == 3,
			"%s holds three necklaces" % case_name)
	_check_case_row(showroom, ["WestWallRearDisplay", "WestWallDisplay"], Vector3.AXIS_Z)
	var west_front_ring := _case_bounds(showroom.get_node("WestWallDisplay"))
	var west_rear_ring := _case_bounds(showroom.get_node("WestWallRearDisplay"))
	var west_front_necklace := _case_bounds(showroom.get_node("WestWindowNecklaceDisplay"))
	var west_rear_necklace := _case_bounds(showroom.get_node("WestRearNecklaceDisplay"))
	var west_front_gap := west_front_necklace.position.z - west_front_ring.end.z
	var west_rear_gap := west_rear_ring.position.z - west_rear_necklace.end.z
	_check(is_equal_approx((west_front_ring.position.z + west_rear_ring.end.z) * 0.5, -13.878)
		and west_front_gap > 0.0 and absf(west_front_gap - west_rear_gap) < 0.002,
		"The west wall cases are centered below the fixtures with matching side gaps")
	_check_case_row(showroom, ["NecklaceTower2", "NecklaceTower4", "NecklaceTower3", "NecklaceTower1",
		"EastWallDisplay"], Vector3.AXIS_Z)
	for tower_name: String in ["EastWallDisplay", "NecklaceTower1", "NecklaceTower2", "NecklaceTower3", "NecklaceTower4"]:
		var bounds := _case_bounds(showroom.get_node(tower_name) as AuirelDisplayCase)
		var gap := 8.31 - bounds.end.x
		_check(gap >= 0.0 and gap < 0.012, "%s sits flush with the restroom partition" % tower_name)
	for case_name: String in ["WestSignatureDisplay", "SignatureCollection", "EastSignatureDisplay", "StaffCorridorRingDisplay", "StaffDoorRingDisplay"]:
		var gap := _case_bounds(showroom.get_node(case_name)).position.z + 20.06
		_check(gap >= 0.0 and gap < 0.012, "%s sits flush with the rear partition" % case_name)
	var necklaces := showroom.find_children("Necklace", "Node3D", true, false)
	_check(necklaces.size() == 31, "Every necklace stand is stocked")
	var fitted: bool = true
	for necklace: Node3D in necklaces:
		var stand := necklace.get_parent().get_parent().get_parent() as Node3D
		var glazing := stand.get_parent().get_parent().get_node("GlassCollision") as CollisionShape3D
		var size := (glazing.shape as BoxShape3D).size
		var bounds := AABB(-size * 0.5, size)
		for mesh: MeshInstance3D in stand.find_children("*", "MeshInstance3D", true, false):
			if mesh.is_visible_in_tree():
				var part := glazing.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
				fitted = fitted and bounds.grow(0.003).encloses(part)
		fitted = fitted and necklace.scene_file_path.begins_with("res://scenes/objects/necklaces/")
		fitted = fitted and (necklace.get_parent() as Node3D).scale.is_equal_approx(Vector3.ONE * 0.35)
	_check(fitted, "The scaled game necklaces and cushions fit inside the case glazing")
	var start := player.position
	_check_passage(player, Vector3(-3.8, 0.185, -8.4), Vector3(-3.8, 0.185, -17.5),
		"The middle aisle is clear from the main entrance")
	_check_passage(player, Vector3(6.6, 0.185, -14.8), Vector3(6.6, 0.185, -19.25),
		"Player can walk alongside the right display row")
	_check_passage(player, Vector3(6.3, 0.185, -14.8), Vector3(6.3, 0.185, -26.7),
		"The showroom opens into the corridor to the rear exit")
	_check_passage(player, Vector3(6.3, 0.185, -23.8), Vector3(-2.5, 0.185, -23.8),
		"The office opens onto the corridor")
	_check_passage(player, Vector3(-2.5, 0.185, -24.1), Vector3(-7.2, 0.185, -24.1),
		"The manager's office is accessible through the office")
	_check_passage(player, Vector3(6.3, 0.185, -24.9), Vector3(12.5, 0.185, -24.9),
		"The security room opens onto the corridor")
	_check_passage(player, Vector3(7.4, 0.185, -12.78), Vector3(12.5, 0.185, -12.78),
		"The restrooms open onto the showroom")
	_check_passage(player, Vector3(11.3, 0.185, -15.86), Vector3(14.0, 0.185, -15.86),
		"The restroom stall has a clear entrance")
	player.position = Vector3(10.5, 0.185, -18.3)
	var partition_hit := player.move_and_collide(Vector3(0, 0, -4.8))
	_check(partition_hit != null and partition_hit.get_collider() == level.get_node("WorldCollision")
		and player.position.z > -20.2, "The security room and restrooms are separated by a solid wall")
	player.position = start


func _check_passage(player: CharacterBody3D, from: Vector3, to: Vector3, message: String) -> void:
	player.position = from
	player.move_and_collide(to - from)
	_check(player.position.distance_to(to) < 0.03, message)


func _check_furniture_contact(level: Node3D, player: CharacterBody3D) -> void:
	var start := player.global_transform
	var display := level.get_node("Furniture/Showroom/WestRingIsland") as PhysicalFurniture
	player.global_position = display.global_position + Vector3(-1.437, 0.0232, 1.582)
	player.velocity = Vector3.ZERO
	var step := 1.0 / float(Engine.physics_ticks_per_second)
	var settled_position := Vector3.ZERO
	var steady := true
	for frame: int in range(66):
		await physics_frame
		player.call("set_server_input", Vector2.UP, true, false, 0.0, 0.0)
		player.call("_simulate_server_movement", step)
		if frame == 40:
			settled_position = player.global_position
		elif frame > 40:
			steady = steady and player.global_position.distance_to(settled_position) < 0.005
			steady = steady and player.get("locomotion_animation") == &"Idle_loop"
	_check(steady and player.is_on_wall(), "Holding movement against the display seam stays still and idle")
	player.call("set_server_input", Vector2.ZERO, false, false, 0.0, 0.0)
	player.global_transform = start
	player.velocity = Vector3.ZERO


func _check_surveillance(level: Node3D, player: CharacterBody3D) -> void:
	var surveillance := level.get_node("Surveillance")
	var ceiling_light := level.get_node("InteriorLights/SecurityLight") as SpotLight3D
	_check(ceiling_light != null and (-ceiling_light.global_basis.z).dot(Vector3.DOWN) > 0.99,
		"The security ceiling fixture directs light down into the room")
	var left := surveillance.get_node("ShowroomMonitor") as Node3D
	var right := surveillance.get_node("RearExitMonitor") as Node3D
	var housing := left.get_node("Housing") as MeshInstance3D
	var half_size := (housing.mesh as BoxMesh).size * 0.5
	var left_edge := left.to_global(Vector3(half_size.x, 0, half_size.z))
	var right_edge := right.to_global(Vector3(-half_size.x, 0, half_size.z))
	_check(left.global_basis.z.x > 0.0 and right.global_basis.z.x < 0.0
		and right_edge.x >= left_edge.x and left_edge.distance_to(right_edge) < 0.01,
		"The two monitors angle inward and meet at their inside edges")

	var space := level.get_world_3d().direct_space_state
	var seat := level.get_node("Furniture/SecurityRoom/MonitorSeat") as Node3D
	var guard := seat.get_node("Guard") as Node3D
	var animation := guard.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_check(animation.current_animation == &"seat/Seated" and not guard.get("patrol_enabled"),
		"The security guard stays seated at the monitors")
	var skeleton := guard.find_child("Skeleton3D", true, false) as Skeleton3D
	var hip := skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin
	var knee := skeleton.get_bone_global_pose(skeleton.find_bone("LeftLowerLeg")).origin
	_check(knee.z > hip.z + 0.28 and absf(hip.y - 0.55) < 0.01, "The guard's hips and knees fit the chair")
	for monitor: Node3D in [left, right]:
		var query := PhysicsRayQueryParameters3D.create(monitor.to_global(Vector3.BACK * 0.4), monitor.global_position)
		_check(space.intersect_ray(query).get("collider") == monitor, "The monitor glass is solid")
	var tower_ray := PhysicsRayQueryParameters3D.create(Vector3(14.75, 0.48, -26.4), Vector3(14.75, 0.48, -27.2))
	_check(space.intersect_ray(tower_ray).get("collider") == level.get_node("WorldCollision"),
		"The security computer tower has solid collision")

	var timer := surveillance.get_node("RefreshTimer") as Timer
	var showroom_feed := surveillance.get_node("ShowroomView") as SubViewport
	var rear_feed := surveillance.get_node("RearExitView") as SubViewport
	var mobile := RenderingServer.get_current_rendering_method() == "mobile"
	_check(timer.is_stopped(), "Security monitors wait for the player to enter")
	var start := player.position
	player.position = Vector3(7.2 if mobile else 12.5, 0.185, -24.9)
	await _frames(4)
	if mobile:
		_check(timer.is_stopped() and showroom_feed.render_target_update_mode == SubViewport.UPDATE_ALWAYS
			and rear_feed.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"Mobile keeps both feeds continuous before the security doorway")
	else:
		_check(not timer.is_stopped(), "Entering the security room enables both camera feeds")
	player.position = start
	await _frames(4)
	_check(timer.is_stopped() and showroom_feed.render_target_update_mode == SubViewport.UPDATE_DISABLED
		and rear_feed.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"The camera feeds stop refreshing after the player leaves")


func _check_case_row(showroom: Node3D, names: Array[String], axis: Vector3.Axis) -> void:
	var previous_end: float = -INF
	for case_name: String in names:
		var bounds := _case_bounds(showroom.get_node(case_name) as AuirelDisplayCase)
		if previous_end != -INF:
			var gap: float = bounds.position[axis] - previous_end
			_check(gap >= 0.0 and gap < 0.08, "%s is next to its neighbor without overlap" % case_name)
		previous_end = bounds.end[axis]


func _case_bounds(display: AuirelDisplayCase) -> AABB:
	var frame := display.get_node("Model").get_child(0) as MeshInstance3D
	return frame.global_transform * frame.get_aabb()


func _check_moving_furniture(level: Node3D, player: CharacterBody3D) -> void:
	var checkout := level.get_node("Furniture/Showroom/CashWrap") as AuirelMovableFurniture
	var carrier := player.get_node("Camera3D/LootCarrier") as LootCarrier
	player.position = checkout.global_position + Vector3(0, 0.025, 1.01)
	var bag := level.get_node("JewelryBags").get_child(0) as JewelryDuffel
	bag.global_transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3(-0.8, 0.1, 0.0))
	bag.linear_velocity = Vector3.ZERO
	bag.angular_velocity = Vector3.ZERO
	await _frames(3)
	_interact(player, bag, bag.global_position)
	_check(bag.is_held_by(player), "Player puts on the duffel before moving furniture")
	_check(carrier.get_prompt(checkout).begins_with("E — "), "Furniture grip prompt appears while wearing the duffel")
	var start := checkout.global_position
	var pickup_point := (checkout.get_node("Collision") as CollisionShape3D).global_position
	_interact(player, checkout, pickup_point)
	_check(carrier.held_loot == checkout and bag.is_held_by(player), "Player can grab the checkout while wearing the duffel")
	carrier.update_duffel_throw(0.25, true, true)
	_check(carrier.duffel_throw_progress == 0.0 and bag.is_held_by(player), "Both hands stay on the checkout when G is pressed")
	carrier.update_duffel_throw(0.0, false, true)
	player.call("set_server_input", Vector2(0, 1), false, false, 0.0, 0.0)
	for frame in 36:
		await physics_frame
		player.call("_simulate_server_movement", 1.0 / 60.0)
	player.call("set_server_input", Vector2.ZERO, false, false, 0.0, 0.0)
	await _frames(48)
	_check(checkout.global_position.z > start.z + 0.20, "Furniture follows movement near the floor")
	_check(not carrier.drop(true) and carrier.held_loot == checkout, "Furniture uses placement instead of throwing")
	player.call("_request_interaction")
	await _frames(30)
	_check(not checkout.is_held_by(player) and checkout.global_position.z > start.z + 0.20 and bag.is_held_by(player),
		"Pressing E puts down the furniture and keeps the duffel on the back")

	var display := level.get_node("Furniture/Showroom/WestRearInnerRings") as AuirelDisplayCase
	var neighbor := level.get_node("Furniture/Showroom/WestRearOuterRings") as AuirelDisplayCase
	var case_start := display.global_position
	var neighbor_start := neighbor.global_position
	player.rotation.y = PI
	player.position = case_start + Vector3(0, 0.025, -1.04)
	_break_case(player, display)
	await _frames(2)
	pickup_point = (display.get_node("Collision") as CollisionShape3D).global_position
	_interact(player, display, pickup_point)
	_check(carrier.held_loot == display, "The player can grab a case in a tight row after breaking its glass")
	player.call("set_server_input", Vector2(0, 1), false, false, PI, 0.0)
	for frame in 42:
		await physics_frame
		player.call("_simulate_server_movement", 1.0 / 60.0)
	player.call("set_server_input", Vector2.ZERO, false, false, PI, 0.0)
	await _frames(40)
	_check(display.global_position.z < case_start.z - 0.4 and
		neighbor.global_position.distance_to(neighbor_start) < 0.02,
		"A case can be pulled out of its row independently")
	player.call("server_reset_to_spawn")
	await _frames(3)
	_check(not display.is_held_by(player) and not bag.is_held_by(player), "Reset releases both furniture and duffel")


func _check_shooting_glass(level: Node3D, player: CharacterBody3D) -> void:
	var stand := level.get_node("PistolStand") as PistolPickup
	player.position = stand.global_position + Vector3(0, -0.375, 1.16)
	_interact(player, stand, stand.global_position + Vector3.UP * 0.15)
	var pistol := player.get("_pistol") as PistolWeapon
	_check(pistol != null and pistol.is_active(), "Auirel has a usable pistol stand")
	if pistol == null:
		return
	# A pickup activates the weapon before its draw animation allows input.
	var draw_timeout := create_timer(1.0)
	while player.weapon_switch_phase != player.WeaponSwitch.READY and draw_timeout.time_left > 0.0:
		await process_frame
	var ready: bool = player.weapon_switch_phase == player.WeaponSwitch.READY
	_check(ready, "The pistol finishes drawing after pickup")
	if ready:
		await _check_armed_duffel(level, player, pistol)
	var display := level.get_node("Furniture/Showroom/EastRingIsland") as AuirelDisplayCase
	var glass := display.get_node("GlassCollision") as CollisionShape3D
	var start := glass.global_position + Vector3(0, 0.1, 0.9)
	var direction := glass.global_position - start
	pistol._on_fired(Transform3D(Basis.looking_at(direction), start))
	await _frames(2)
	_check(display.broken and _pickups(display).size() == 2, "The weapon ray exposes the ring trays")

	var window := level.get_node("StorefrontWindows/EastInner") as AuirelBreakableWindow
	var window_point := window.global_position + Vector3(0.65, -0.6, 0)
	start = window_point + Vector3.FORWARD * 0.72
	pistol._on_fired(Transform3D(Basis.looking_at(window_point - start), start))
	await _frames(2)
	_check(window.broken and not window.get_node("Pane").visible, "A shot from inside shatters the storefront pane")

	var near_window := level.get_node("StorefrontWindows/WestInner") as AuirelBreakableWindow
	player.position = Vector3(near_window.position.x + 0.65, 0.184, near_window.position.z + 0.376)
	await _fire_at_entrance(player, pistol)
	_check(near_window.broken, "A pistol shot shatters the pane even when the muzzle extends through it")

	var front := level.get_node("FrontDoors") as AuirelRearDoors
	var left := front.get_node("LeftHinge") as AuirelFrontDoorLeaf
	var right := front.get_node("RightHinge") as AuirelFrontDoorLeaf
	player.position = front.global_position + Vector3(-1.12, 0.0232, 0.388)
	await _fire_at_entrance(player, pistol)
	_check(left.glass_broken and not left.get_node("Glazing").visible and not right.glass_broken,
		"A shot through the closed left door shatters only its glass")
	_check_break_sound(left)
	var pane := left.get_node("GlassCollision") as CollisionShape3D
	var center := pane.global_position
	var space := level.get_world_3d().direct_space_state
	var through_glass := PhysicsRayQueryParameters3D.create(center + Vector3.BACK, center + Vector3.FORWARD)
	_check(pane.disabled and space.intersect_ray(through_glass).is_empty(),
		"The opening is clear after the door glass shatters")

	var rifle := (load("res://scenes/objects/ar15_weapon.tscn") as PackedScene).instantiate() as AR15Weapon
	pistol.deactivate()
	player.call("unequip_pistol", pistol)
	pistol.queue_free()
	player.call("equip_pistol", rifle)
	rifle.shot_audio.stream = null
	player.position = front.global_position + Vector3(0.55, 0.0232, 0.388)
	var camera := player.get_node("Camera3D") as Camera3D
	camera.look_at(camera.global_position + Vector3.FORWARD)
	var mount := rifle.get_parent() as PistolAim
	mount.show()
	mount.reset_aim()
	mount.update_pose(1.0, false)
	rifle.pull_trigger()
	rifle.release_trigger()
	await _frames(3)
	_check(rifle.ammo == AR15Weapon.MAGAZINE_SIZE - 1 and right.glass_broken,
		"The rifle shatters the right door glass from close range")
	_check_front_handle_mounts(left, player)
	_check_front_handle_mounts(right, player)

	var stile := left.get_node("LatchStileCollision") as CollisionShape3D
	player.position = Vector3(stile.global_position.x, 0.184, front.global_position.z + 1.948)
	await _frames(2)
	_interact(player, left, stile.global_position)
	await _frames(50)
	_check(front.open_fraction == 1.0, "The solid frame still opens after its glass breaks")
	_check_front_handle_mounts(left, player)
	_check_front_handle_mounts(right, player)


func _check_front_handle_mounts(leaf: AuirelFrontDoorLeaf, player: CharacterBody3D) -> void:
	var stile := leaf.get_node("LatchStile") as MeshInstance3D
	var stile_bounds := stile.transform * stile.get_aabb()
	for side: String in ["Inside", "Outside"]:
		var handle := leaf.get_node(side + "Handle") as MeshInstance3D
		var mount := leaf.get_node(side + "HandleMount") as MeshInstance3D
		var collision := leaf.get_node(side + "HandleMountCollision") as CollisionShape3D
		var bounds := mount.transform * mount.get_aabb()
		var ray_origin := mount.global_position + leaf.global_basis.z * signf(mount.position.z) * 0.16
		var ray := PhysicsRayQueryParameters3D.create(ray_origin, mount.global_position, 1, [player.get_rid()])
		var hit := leaf.get_world_3d().direct_space_state.intersect_ray(ray)
		var hits_mount: bool = (hit.get("collider") == leaf
			and leaf.shape_owner_get_owner(leaf.shape_find_owner(hit.shape)) == collision)
		_check(mount.is_visible_in_tree() and bounds.intersects(stile_bounds)
			and bounds.intersects(handle.transform * handle.get_aabb()) and hits_mount,
			"%s %s handle has a solid connection to the frame" % [leaf.name, side.to_lower()])


func _check_armed_duffel(level: Node3D, player: CharacterBody3D, pistol: PistolWeapon) -> void:
	var bags := level.get_node("JewelryBags")
	if bags.get_child_count() < 2:
		_check(false, "A duffel is available for the armed pickup check")
		return
	var bag := bags.get_child(1) as JewelryDuffel
	var carrier := player.get_node("Camera3D/LootCarrier") as LootCarrier
	var mount := player.get_node("Camera3D/PistolMount") as PistolAim
	player.global_position = Vector3(bag.global_position.x, 0.184, bag.global_position.z + 0.75)
	await _frames(2)
	_interact(player, bag, bag.global_position)
	await process_frame
	_check(carrier.worn_duffel == bag and mount.visible and player.get("pistol_drawn"),
		"Picking up the duffel keeps the pistol drawn")
	var prompt := carrier.get_prompt(null)
	_check(prompt.contains("Hold G") and prompt.contains("Throw"),
		"The armed duffel prompt shows the hold-to-throw control")

	var camera := mount.get_parent() as Camera3D
	camera.look_at(camera.global_position + Vector3(0, 1, -0.2))
	var ammo := pistol.pistol.ammo
	var previous_mouse_mode := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var shoot := InputEventAction.new()
	shoot.action = &"shoot"
	shoot.pressed = true
	if DisplayServer.get_name() == "headless":
		player.call("_unhandled_input", shoot)
	else:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		player.call("_unhandled_input", click)
	await create_timer(0.30).timeout
	shoot.pressed = false
	player.call("_unhandled_input", shoot)
	_check(pistol.pistol.ammo == ammo - 1 and carrier.worn_duffel == bag,
		"Fire input shoots the drawn pistol while the duffel stays on the back")
	var reload_input := InputEventAction.new()
	reload_input.action = &"reload"
	reload_input.pressed = true
	player.call("_unhandled_input", reload_input)
	_check(pistol.pistol.is_reloading() and carrier.worn_duffel == bag,
		"Reload input works while wearing the duffel")
	var reload_timeout := create_timer(3.0)
	while pistol.pistol.is_reloading() and reload_timeout.time_left > 0.0:
		await process_frame
	_check(pistol.pistol.ammo == pistol.pistol.magazine_size and carrier.worn_duffel == bag,
		"The reload refills the magazine while the duffel stays on the back")
	# Throw from open pavement clear of display cases and entrance guards.
	player.global_position = THROW_POINT
	camera.look_at(camera.global_position + Vector3.UP * 0.25 + Vector3.BACK)
	await _frames(3)
	if DisplayServer.get_name() == "headless":
		carrier.update_duffel_throw(LootCarrier.DUFFEL_THROW_TIME + 0.01, true, true)
		carrier.update_duffel_throw(0.0, false, true)
	else:
		var indicator := player.get_node("InteractionUI/DuffelThrowIndicator") as Control
		player.set_physics_process(true)
		player.set("_look_yaw", player.rotation.y)
		player.set("_look_pitch", camera.rotation.x)
		var g := InputEventKey.new()
		g.physical_keycode = KEY_G
		g.pressed = true
		Input.parse_input_event(g)
		await create_timer(0.25).timeout
		_check(indicator.visible and carrier.duffel_throw_progress > 0.0 and carrier.worn_duffel == bag,
			"The charge ring appears while holding the physical G key")
		g.pressed = false
		Input.parse_input_event(g)
		await _frames(2)
		_check(not indicator.visible and carrier.worn_duffel == bag, "The charge ring hides when G is released")
		g.pressed = true
		Input.parse_input_event(g)
		await create_timer(LootCarrier.DUFFEL_THROW_TIME + 0.15).timeout
		g.pressed = false
		Input.parse_input_event(g)
		player.set_physics_process(false)
		_check(not indicator.visible, "The charge ring hides after the throw")
	_check(carrier.worn_duffel == null and mount.visible and player.get("pistol_drawn"),
		"Holding G throws the duffel while the weapon stays drawn")
	Input.mouse_mode = previous_mouse_mode


func _fire_at_entrance(player: CharacterBody3D, pistol: PistolWeapon) -> void:
	var camera := player.get_node("Camera3D") as Camera3D
	camera.look_at(camera.global_position + Vector3.FORWARD)
	var mount := pistol.get_parent() as PistolAim
	mount.reset_aim()
	mount.update_pose(1.0, false)
	pistol.motion.reset()
	pistol.shot_audio.stream = null
	var ammo := pistol.pistol.ammo
	pistol.pull_trigger()
	await create_timer(0.30).timeout
	pistol.release_trigger()
	_check(pistol.pistol.ammo == ammo - 1, "The equipped pistol fires through its regular trigger path")


func _break_case(player: CharacterBody3D, display: AuirelDisplayCase) -> void:
	var target := display.get_node("GlassInteraction") as Area3D
	var volume := target.get_node("RayTarget") as CollisionShape3D
	_interact(player, target, volume.global_position)
	_check(display.broken, "%s glass breaks via E" % display.name)
	_check_break_sound(display)


func _pickups(display: AuirelDisplayCase) -> Array[AuirelJewelryPickup]:
	var result: Array[AuirelJewelryPickup] = []
	for child: Node in display.get_children():
		if child is AuirelJewelryPickup:
			result.append(child)
	return result


func _interact(player: CharacterBody3D, target: Node3D, point: Vector3) -> void:
	var camera := player.get_node("Camera3D") as Camera3D
	camera.look_at(point)
	var ray := camera.get_node("InteractionRay") as RayCast3D
	ray.force_raycast_update()
	_check(ray.get_collider() == target, "Player ray reaches %s (hit %s)" % [target.name, ray.get_collider()])
	player.call("_request_interaction")


func _frames(count: int) -> void:
	for index in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)


func _check_break_sound(source: Node3D) -> void:
	var sound := source.get_node_or_null("GlassBreakSound") as AudioStreamPlayer3D
	_check(sound != null and sound.stream == AuirelGlassShards.BREAK_SOUND and sound.bus == &"SFX", "Glass break plays supplied spatial sound through SFX")
