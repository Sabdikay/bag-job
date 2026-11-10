extends SceneTree
## Stress the remaining physical money bags, including downward release.

var failures: int = 0
var minimum_bottom: float = INF
var maximum_settled_speed: float = 0.0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(40, 0.4, 40)
	collision.shape = shape
	floor.position.y = -0.2
	floor.add_child(collision)
	world.add_child(floor)
	var actor := (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
	world.add_child(actor)
	actor.set_physics_process(false)
	actor.position = Vector3(0, 0, 2)
	var anchor := actor.get_node("Camera3D/LootCarrier") as Node3D
	var cash := (load("res://scenes/objects/cash_packing_station.tscn") as PackedScene).instantiate() as CashPackingStation
	cash.position = Vector3(10, 0, 0)
	world.add_child(cash)
	cash.sealed = true
	var bag := (load("res://scenes/objects/money_bag.tscn") as PackedScene).instantiate() as CarryableLoot
	world.add_child(bag)
	var duffel := cash.get_node("Duffel") as CarryableLoot
	await physics_frame
	await physics_frame
	for loot: CarryableLoot in [bag, duffel]:
		for trial: int in range(16):
			loot.freeze = true
			loot.global_transform = Transform3D(Basis.from_euler(Vector3(trial * 0.31, trial * 0.57, trial * 0.23)), Vector3(0, 0.8 + (trial % 3) * 0.6, -0.7))
			loot.linear_velocity = Vector3.ZERO
			loot.angular_velocity = Vector3.ZERO
			await physics_frame
			loot.freeze = false
			loot.linear_velocity = Vector3((trial % 3 - 1) * 6.0, -float(5 + trial), 0)
			loot.angular_velocity = Vector3(3, 5, 2)
			for frame: int in range(240):
				await physics_frame
				var body_shape := loot.get_node("Collision") as CollisionShape3D
				var half: Vector3 = (body_shape.shape as BoxShape3D).size * 0.5
				var basis: Basis = body_shape.global_basis
				var support: float = absf(basis.x.y) * half.x + absf(basis.y.y) * half.y + absf(basis.z.y) * half.z
				var bottom: float = body_shape.global_position.y - support
				if bottom < minimum_bottom and bottom < -0.04:
					print("Penetration: %s trial=%d frame=%d bottom=%.4f center=%s velocity=%s" % [loot.name, trial, frame, bottom, loot.global_position, loot.linear_velocity])
				minimum_bottom = minf(minimum_bottom, bottom)
				if frame > 200:
					if loot.linear_velocity.length() > maximum_settled_speed and loot.linear_velocity.length() > 0.2:
						print("Settling: %s trial=%d frame=%d velocity=%s spin=%s" % [loot.name, trial, frame, loot.linear_velocity, loot.angular_velocity])
					maximum_settled_speed = maxf(maximum_settled_speed, loot.linear_velocity.length())
	# Aim an actual held bag's target below the floor to reproduce spring fighting.
	bag.freeze = true
	bag.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0))
	await physics_frame
	bag.freeze = false
	await physics_frame
	_check(bag.try_pick_up(actor, actor.camera, anchor), "Floor stress uses a genuinely held money bag")
	anchor.global_position = Vector3(0, -0.4, 0)
	var held_min_y: float = INF
	for frame: int in range(180):
		await physics_frame
		held_min_y = minf(held_min_y, bag.global_position.y)
	_check(held_min_y > 0.15, "Below-floor carry target cannot drag a bag through the ground")
	bag.release(actor, Vector3.DOWN)
	for frame: int in range(180):
		await physics_frame
	_check(bag.global_position.y > 0.15 and bag.linear_velocity.length() < 0.2,
		"Downward throw settles rather than sticking and shaking")
	print("Floor stress: 32 throws; lowest collision bottom=%.5f; worst settled speed=%.5f" % [minimum_bottom, maximum_settled_speed])
	_check(minimum_bottom > -0.04, "Money bags do not tunnel through the 0.4m showroom-style floor")
	_check(maximum_settled_speed < 0.2, "Repeatedly thrown money bags settle without sustained jitter")
	current_scene = null
	actor = null
	bag = null
	duffel = null
	world.queue_free()
	await process_frame
	await process_frame
	print("Loot floor stress: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)
