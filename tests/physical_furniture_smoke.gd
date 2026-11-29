extends SceneTree
## Godot --headless --path . --script res://tests/physical_furniture_smoke.gd

const ImpactSurface := preload("res://scripts/presentation/bullet_impact_surface.gd")

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	var world := current_scene as NetworkWorld
	world.play_offline()
	var player := world.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	var props := world.get_node("Props/Furniture")
	var chair := props.get_node("Chair") as PhysicalFurniture
	var table := props.get_node("Table") as PhysicalFurniture
	var cabinet := props.get_node("DisplayCase") as PhysicalFurniture
	await _frames(12)
	_check(chair.get_mode_for(player) == PhysicalFurniture.Mode.LIFT, "The chair can lift")
	_check(table.get_mode_for(player) == PhysicalFurniture.Mode.DRAG
		and cabinet.get_mode_for(player) == PhysicalFurniture.Mode.DRAG, "The table and case use floor drag")
	player.set("furniture_grip_strength", 5.0)
	_check(cabinet.get_mode_for(player) == PhysicalFurniture.Mode.IDLE, "A weak grip cannot move the case")
	player.set("furniture_grip_strength", 36.0)
	await _check_chair(world, player, chair)
	await _check_drag(player, table, cabinet)
	await _check_fitted_contacts(table, cabinet)
	await _check_player_contact(player, props.get_node("../MoneyBag") as CarryableLoot)
	print("Physical furniture smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_player_contact(player: CharacterBody3D, bag: CarryableLoot) -> void:
	var floor := StaticBody3D.new()
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(8, 0.2, 8)
	floor_collision.shape = floor_shape
	floor.add_child(floor_collision)
	current_scene.add_child(floor)
	floor.position = Vector3(40, -0.1, -65)
	bag.global_transform = Transform3D(Basis.IDENTITY, Vector3(40, 0.28, -65))
	bag.linear_velocity = Vector3.ZERO
	bag.angular_velocity = Vector3.ZERO
	bag.sleeping = false
	player.global_position = Vector3(40.22, 0.01, -62.8)
	player.velocity = Vector3.ZERO
	await _frames(85)
	var resting := bag.global_transform
	var contacts := 0
	player.call("set_server_input", Vector2(0, -1), false, false, 0.0, 0.0)
	for i in 96:
		await physics_frame
		player.call("_simulate_server_movement", 1.0 / 60.0)
		for index in player.get_slide_collision_count():
			if player.get_slide_collision(index).get_collider() == bag:
				contacts += 1
				break
	player.call("set_server_input", Vector2.ZERO, false, false, 0.0, 0.0)
	_check(contacts > 30 and player.global_position.z > bag.global_position.z,
		"The player capsule stops at physical loot instead of passing into it")
	_check(bag.global_position.distance_to(resting.origin) < 0.025
		and bag.global_basis.get_rotation_quaternion().angle_to(resting.basis.get_rotation_quaternion()) < 0.04,
		"Sustained player contact keeps the grounded loot steady")


func _check_fitted_contacts(table: PhysicalFurniture, cabinet: PhysicalFurniture) -> void:
	var gap_start := table.to_global(Vector3(-0.5, 0.35, -0.75))
	var gap_end := table.to_global(Vector3(-0.5, 0.35, 0.25))
	_check(ImpactSurface.intersect(table, gap_start, gap_end).is_empty(), "Shots cannot leave marks in the desk opening")
	var rail_start := cabinet.to_global(Vector3(1.0, 1.0, 0.0))
	var rail_end := cabinet.to_global(Vector3(0.75, 1.0, 0.0))
	var impact := ImpactSurface.intersect(cabinet, rail_start, rail_end)
	_check(not impact.is_empty() and absf(cabinet.to_local(impact["position"]).x - 0.8505) < 0.003,
		"The case hit resolves to the glass surface inside the frame")
	table.global_transform = Transform3D(Basis(Vector3.FORWARD, 0.65), Vector3(3, 0.90, 5))
	table.linear_velocity = Vector3.ZERO
	table.angular_velocity = Vector3.ZERO
	table.sleeping = false
	await _frames(220)
	_check(table.sleeping and absf(table.global_basis.y.dot(Vector3.UP)) > 0.98,
		"A desk dropped onto one side settles on its feet or top")
	_check(cabinet.sleeping, "The released display case settles against the floor")


func _check_chair(world: NetworkWorld, player: CharacterBody3D, chair: PhysicalFurniture) -> void:
	var stand := world.get_node("Props/WeaponWall/PistolPickup") as PistolPickup
	stand.interact(player)
	await _grab(player, chair, Vector3.BACK, 0.88)
	_check(chair.global_position.y < 0.13, "The chair starts from the floor without a teleport")
	await _frames(45)
	_check(chair.hold_mode == PhysicalFurniture.Mode.CARRY and chair.global_position.y > 0.25,
		"The chair lifts into carry (height %.3f, mode %d)" % [chair.global_position.y, chair.hold_mode])
	var skeleton := player.get("_skeleton") as Skeleton3D
	var right := skeleton.get_node("RightHandTarget") as Node3D
	var left := skeleton.get_node("LeftHandTarget") as Node3D
	_check(right.global_position.distance_to(chair.hand_grip(true).global_position) < 0.015
		and left.global_position.distance_to(chair.hand_grip(false).global_position) < 0.015,
		"Both hand targets follow the chair's grips")
	var wrist_errors: Array[float] = []
	skeleton.skeleton_updated.connect(func() -> void:
		for side: String in ["Right", "Left"]:
			var marker := right if side == "Right" else left
			var wrist := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(side + "Hand"))
			wrist_errors.append(wrist.origin.distance_to(marker.global_position))
	, CONNECT_ONE_SHOT)
	await process_frame
	await process_frame
	_check(wrist_errors.size() == 2 and wrist_errors.max() < 0.05,
		"Both solved wrists reach the chair (%s)" % [wrist_errors])
	_check(not player.get("pistol_drawn"), "Holding furniture stows the equipped weapon")
	var original := chair.global_position
	player.call("set_server_input", Vector2.ZERO, false, false, 1.9, -0.08)
	await _frames(20)
	_check(Vector2(chair.position.x - original.x, chair.position.z - original.z).length() < 0.19,
		"Turning the camera does not swing the chair around the player")
	player.call("set_server_input", Vector2.ZERO, false, false, 0.0, -0.08)
	var support := StaticBody3D.new()
	var top := CollisionShape3D.new()
	var platform := BoxShape3D.new()
	platform.size = Vector3(0.96, 0.15, 0.96)
	top.shape = platform
	support.add_child(top)
	world.add_child(support)
	support.position = Vector3(chair.global_position.x, 0.32, chair.global_position.z)
	player.call("server_interact", null)
	await _frames(50)
	_check(absf(chair.global_position.y - 0.395) < 0.06 and chair.linear_velocity.length() < 0.1,
		"E places the chair on a raised surface")
	support.queue_free()
	await _frames(45)
	await _grab(player, chair, Vector3.BACK, 0.88)
	await _frames(38)
	var start := chair.global_position
	player.call("set_server_input", Vector2.ZERO, false, false, 0.0, -0.03)
	player.call("server_throw")
	await _frames(8)
	_check(chair.hold_mode == PhysicalFurniture.Mode.THROW and chair.position.z < start.z - 0.2,
		"LMB releases the chair with a physical impulse")
	await _frames(150)
	_check(chair.sleeping and chair.global_position.y < 0.48, "The thrown chair lands and settles")
	chair.reset_to_spawn()
	await _frames(15)


func _check_drag(player: CharacterBody3D, table: PhysicalFurniture, cabinet: PhysicalFurniture) -> void:
	await _grab(player, table, Vector3.BACK, 1.14)
	await _frames(30)
	await _check_table_grip(player, table)
	var start := table.global_position
	await _move(player, Vector2(0, 1), 46)
	var table_distance := table.global_position.distance_to(start)
	_check(table_distance > 0.25 and table.global_position.y < 0.06,
		"The table follows backward movement on the floor (%.2f m, height %.3f)" % [table_distance, table.global_position.y])
	var ramp := StaticBody3D.new()
	var ramp_collider := CollisionShape3D.new()
	var ramp_shape := BoxShape3D.new()
	ramp_shape.size = Vector3(3.0, 0.13, 1.8)
	ramp_collider.shape = ramp_shape
	ramp.add_child(ramp_collider)
	table.get_parent().add_child(ramp)
	ramp.global_position = table.global_position + Vector3(0, 0.062, 1.55)
	ramp.rotation.x = -0.14
	await _frames(2)
	await _move(player, Vector2(0, 1), 72)
	_check(table.global_position.y > 0.075 and table.global_position.y < 0.40,
		"The dragging table follows a shallow uneven surface (height %.3f, offset %.3f)" % [
			table.global_position.y, table.global_position.z - ramp.global_position.z
		])
	ramp.queue_free()
	player.call("server_interact", null)
	await _grab(player, cabinet, Vector3.BACK, 1.02)
	start = cabinet.global_position
	await _move(player, Vector2(0, 1), 46)
	var cabinet_distance := cabinet.global_position.distance_to(start)
	_check(cabinet_distance > 0.15 and cabinet_distance < table_distance,
		"The heavier cabinet drags slower than the table (%.2f vs %.2f m)" % [cabinet_distance, table_distance])
	var carrier := player.get("loot_carrier") as LootCarrier
	_check(not carrier.drop(true) and carrier.held_loot == cabinet, "A floor drag cannot throw the cabinet")
	var original_yaw := cabinet.rotation.y
	await _move(player, Vector2(-1, 0), 90)
	_check(absf(angle_difference(original_yaw, cabinet.rotation.y)) > 0.07, "The cabinet turns during a sidestep")
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.6, 2, 0.22)
	collision.shape = shape
	wall.add_child(collision)
	cabinet.get_parent().add_child(wall)
	wall.global_position = cabinet.global_position + Vector3(0, 1, -1.16)
	await _frames(2)
	await _move(player, Vector2(0, -1), 185)
	_check(cabinet.global_position.z > wall.global_position.z + 0.25 and cabinet.global_position.y < 0.13,
		"The cabinet stops at a wall without lifting or tunneling")
	_check(carrier.held_loot == cabinet, "Pushing against the wall preserves the grip")
	player.global_position += Vector3(0, 0, 2.8)
	await _frames(6)
	_check(carrier.held_loot == null and player.get("furniture_path").is_empty(),
		"Losing contact releases the carry slot and hand targets")


func _check_table_grip(player: CharacterBody3D, table: PhysicalFurniture) -> void:
	var skeleton := player.get("_skeleton") as Skeleton3D
	var reach_errors: Array[float] = []
	var palm_angles: Array[float] = []
	skeleton.skeleton_updated.connect(func() -> void:
		for side: String in ["Right", "Left"]:
			var right := side == "Right"
			var grip := table.hand_grip(right)
			var pose := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(side + "Hand"))
			reach_errors.append(pose.origin.distance_to(grip.global_position))
			var palm := pose.basis.x * (-1.0 if right else 1.0)
			palm_angles.append(palm.angle_to(-grip.global_basis.y))
	, CONNECT_ONE_SHOT)
	await process_frame
	await process_frame
	_check(reach_errors.size() == 2 and reach_errors.max() < 0.07 and palm_angles.max() < 0.15,
		"Table wrists reach the edge with both palms facing the surface (%s, %s)" % [reach_errors, palm_angles])


func _grab(player: CharacterBody3D, prop: PhysicalFurniture, side: Vector3, distance: float) -> void:
	var offset := side * distance
	player.global_position = Vector3(prop.global_position.x + offset.x, 0.025, prop.global_position.z + offset.z)
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	var camera := player.get_node("Camera3D") as Camera3D
	camera.look_at((prop.get_node("Collision") as CollisionShape3D).global_position)
	# The local look state drives presentation even with physics disabled.
	player.set("_look_yaw", 0.0)
	player.set("_look_pitch", camera.rotation.x)
	await _frames(2)
	player.call("_request_interaction")
	_check((player.get("loot_carrier") as LootCarrier).held_loot == prop, "E grabs %s" % prop.display_name)


func _move(player: CharacterBody3D, input: Vector2, frames: int) -> void:
	player.call("set_server_input", input, true, false, 0.0, 0.0)
	for index in frames:
		await physics_frame
		player.call("_simulate_server_movement", 1.0 / 60.0)
	player.call("set_server_input", Vector2.ZERO, false, false, 0.0, 0.0)


func _frames(count: int) -> void:
	for index in count:
		await physics_frame


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		_failures += 1
		push_error("FAIL: " + description)
