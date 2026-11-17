extends SceneTree
## Run with Godot --headless --path . --script res://tests/auirel_smoke.gd

const TEST_ROOM := "res://scenes/greybox_test_room.tscn"
const AUIREL := "res://scenes/levels/auirel.tscn"
var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(25.0).timeout.connect(func() -> void:
		push_error("Auirel smoke check timed out")
		quit(1))
	_check(change_scene_to_file(TEST_ROOM) == OK, "Test Room loads")
	await scene_changed
	(current_scene as NetworkWorld).play_offline()
	var settings := root.get_node("SettingsMenu") as CanvasLayer
	settings.call("open_settings")
	var button := settings.get_node("%TravelButton") as Button
	_check(button.visible and not button.disabled, "Test Room exposes the Auirel button")
	button.pressed.emit()
	_check(paused and settings.get_node("LoadingOverlay").visible, "Travel shows a loading screen")
	await scene_changed
	await process_frame
	_check(current_scene.scene_file_path == AUIREL and not paused, "Travel loads the playable district")
	var level := current_scene as Node3D
	var player := level.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	await _frames(3)

	_check_scale(level, player)
	_check_store_layout(level, player)
	await _check_storefront(level, player)
	await _check_doors(level, player)
	await _check_jewelry(level, player)
	await _check_moving_furniture(level, player)
	await _check_shooting_glass(level, player)

	settings.call("open_settings")
	_check(button.visible and button.text == "Вернуться в Test Room", "Auirel exposes the return button")
	button.pressed.emit()
	await scene_changed
	for index in 3:
		await process_frame
	_check(current_scene.scene_file_path == TEST_ROOM and not paused and not settings.visible,
		"Return loads the original room and resumes the game")
	print("Auirel smoke check: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_scale(level: Node3D, player: CharacterBody3D) -> void:
	var road := level.get_node("WorldCollision/Road_slab") as CollisionShape3D
	var shop := level.get_node("WorldCollision/ShopFinishedFloor") as CollisionShape3D
	var checkout := level.get_node("Furniture/Showroom/CashWrap") as AuirelMovableFurniture
	var glass := level.get_node("Furniture/Showroom/WestRingIsland/GlassCollision") as CollisionShape3D
	var capsule := player.get_node("CollisionShape3D") as CollisionShape3D
	_check((road.shape as BoxShape3D).size.is_equal_approx(Vector3(99.6, 0.504, 60.0)),
		"District footprint grows by 20%")
	_check((shop.shape as BoxShape3D).size.is_equal_approx(Vector3(20.928, 0.0192, 13.764)),
		"Showroom floor grows by 20%")
	_check(checkout.global_basis.get_scale().is_equal_approx(Vector3.ONE),
		"Checkout keeps its original model scale")
	_check(is_equal_approx((glass.shape as BoxShape3D).size.x, 2.674),
		"Display case keeps its original width")
	_check(is_equal_approx((capsule.shape as CapsuleShape3D).height, 1.8),
		"Player retains the original height")
	var safe := level.get_node("Furniture/Office/Safe") as OpenableSafe
	var back := safe.get_node("BackWallCollision") as CollisionShape3D
	var back_size := (back.shape as BoxShape3D).size
	var gap := back.global_position.z - back_size.z * 0.5 + 15.46 * 1.2
	_check(is_equal_approx(back_size.z, 0.108) and absf(gap - 0.03) < 0.001,
		"Compact safe keeps its size and sits 3 cm from the rear wall")
	var ground := level.get_world_3d().direct_space_state
	for center_z: float in [-0.54, 6.66]:
		var ramp_point := Vector3(-25.86, 0.072, center_z)
		var ray := PhysicsRayQueryParameters3D.create(ramp_point + Vector3.UP, ramp_point + Vector3.DOWN)
		var hit := ground.intersect_ray(ray)
		_check(not hit.is_empty() and absf((hit.position as Vector3).y - ramp_point.y) < 0.002,
			"Crosswalk curb has a continuous ramp from the road")


func _check_storefront(level: Node3D, player: CharacterBody3D) -> void:
	var windows := level.get_node("StorefrontWindows")
	var west := windows.get_node("WestOuter") as AuirelBreakableWindow
	var sidelight := windows.get_node("WestSidelight/Collision") as CollisionShape3D
	_check(windows.get_child_count() == 6 and is_equal_approx((sidelight.shape as BoxShape3D).size.x, 0.396),
		"Six storefront panes have independent collision, including the narrow sidelight")
	var aim := Vector3(west.global_position.x + 0.65, 1.64, west.global_position.z)
	player.position = Vector3(aim.x, 0.184, -3.42)
	var space := level.get_world_3d().direct_space_state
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
	player.position = Vector3(-0.564, 0.184, -2.616)


func _check_doors(level: Node3D, player: CharacterBody3D) -> void:
	var front := level.get_node("FrontDoors") as AuirelRearDoors
	var back := level.get_node("Furniture/RearExitDoors") as AuirelRearDoors
	_check(front.open_fraction == 0.0 and back.open_fraction == 0.0, "Both entrances start closed")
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


func _check_jewelry(level: Node3D, player: CharacterBody3D) -> void:
	var showroom := level.get_node("Furniture/Showroom")
	var rings := showroom.get_node("WestRingIsland") as AuirelDisplayCase
	var necklaces := showroom.get_node("SignatureCollection") as AuirelDisplayCase
	_check(_pickups(rings).is_empty() and not rings.broken, "Intact glass protects jewelry")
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
	var point := Vector3(-3.0, 0.184, -3.25)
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
	_check(case_count == 20, "Expected 20 separately movable display cases, found %d" % case_count)
	_check_case_row(showroom, ["WestOuterDisplay", "WestRingIsland", "WestEntryDisplay"], Vector3.AXIS_X)
	_check_case_row(showroom, ["EastEntryDisplay", "EastRingIsland", "EastOuterDisplay"], Vector3.AXIS_X)
	_check_case_row(showroom, ["WestWindowDisplay", "WestInnerWindowDisplay"], Vector3.AXIS_X)
	_check_case_row(showroom, ["EastInnerWindowDisplay", "EastWindowDisplay"], Vector3.AXIS_X)
	_check_case_row(showroom, ["WestSignatureDisplay", "SignatureCollection", "EastSignatureDisplay"], Vector3.AXIS_X)
	_check_case_row(showroom, ["WestWallRearDisplay", "WestWallDisplay"], Vector3.AXIS_Z)
	_check_case_row(showroom, ["NecklaceTower2", "NecklaceTower4", "NecklaceTower3", "NecklaceTower1",
		"EastWallDisplay"], Vector3.AXIS_Z)
	var east_wall_trim_x := 10.146
	for tower_name: String in ["NecklaceTower1", "NecklaceTower2", "NecklaceTower3", "NecklaceTower4"]:
		var bounds := _case_bounds(showroom.get_node(tower_name) as AuirelDisplayCase)
		var gap := east_wall_trim_x - bounds.end.x
		_check(gap >= 0.0 and gap < 0.09, "%s sits by the right wall trim" % tower_name)
	var necklaces := showroom.find_children("Necklace", "Node3D", true, false)
	_check(necklaces.size() == 25, "Every necklace stand is stocked")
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
	player.position = Vector3(0, 0.185, -5.75)
	player.move_and_collide(Vector3(0, 0, -5.15))
	_check(player.position.z < -10.88, "The middle aisle is clear from the entrance")
	player.position = Vector3(8.9, 0.185, -8.8)
	player.move_and_collide(Vector3(0, 0, -5.5))
	_check(player.position.z < -14.28, "Player can walk alongside the right display row")
	player.position = Vector3(7.38, 0.185, -9.3)
	player.move_and_collide(Vector3(0, 0, -8.0))
	_check(player.position.z < -17.28, "Service corridor remains open to the rear exit")
	player.position = start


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

	var display := level.get_node("Furniture/Showroom/WestOuterDisplay") as AuirelDisplayCase
	var neighbor := level.get_node("Furniture/Showroom/WestRingIsland") as AuirelDisplayCase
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
	await _check_armed_duffel(level, player, pistol)
	var display := level.get_node("Furniture/Showroom/EastRingIsland") as AuirelDisplayCase
	var glass := display.get_node("GlassCollision") as CollisionShape3D
	var start := glass.global_position + Vector3(0, 0.1, 0.9)
	var direction := glass.global_position - start
	pistol._on_fired(Transform3D(Basis.looking_at(direction), start))
	await _frames(2)
	_check(display.broken and _pickups(display).size() == 2, "The weapon ray exposes the ring trays")

	var window := level.get_node("StorefrontWindows/EastOuter") as AuirelBreakableWindow
	var window_point := window.global_position + Vector3(0.65, -0.6, 0)
	start = window_point + Vector3.FORWARD * 0.72
	pistol._on_fired(Transform3D(Basis.looking_at(window_point - start), start))
	await _frames(2)
	_check(window.broken and not window.get_node("Pane").visible, "A shot from inside shatters the storefront pane")

	var near_window := level.get_node("StorefrontWindows/WestInner") as AuirelBreakableWindow
	player.position = Vector3(near_window.position.x + 0.65, 0.184, -4.28)
	await _fire_at_entrance(player, pistol)
	_check(near_window.broken, "A pistol shot shatters the pane even when the muzzle extends through it")

	var front := level.get_node("FrontDoors") as AuirelRearDoors
	var left := front.get_node("LeftHinge") as AuirelFrontDoorLeaf
	var right := front.get_node("RightHinge") as AuirelFrontDoorLeaf
	player.position = Vector3(-1.12, 0.184, -4.28)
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
	player.position = Vector3(0.55, 0.184, -4.28)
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

	var stile := left.get_node("LatchStileCollision") as CollisionShape3D
	player.position = Vector3(stile.global_position.x, 0.184, -2.72)
	_interact(player, left, stile.global_position)
	await _frames(50)
	_check(front.open_fraction == 1.0, "The solid frame still opens after its glass breaks")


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
	await create_timer(1.6).timeout
	# Throw from open pavement clear of the display cases.
	player.global_position = Vector3(-3.0, 0.184, -3.25)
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
