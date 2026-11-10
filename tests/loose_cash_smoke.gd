extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(world)
	current_scene = world
	await process_frame
	world.play_offline()
	var actor := world.get_node("TestPlayer") as CharacterBody3D
	actor.set_physics_process(false)
	var note := world.get_node("Props/MoneyDisplay/BanknoteSingle") as LooseCashPickup
	var stack := world.get_node("Props/MoneyDisplay/BanknoteStack") as LooseCashPickup
	var original: Vector3 = note.global_position
	_check(note is Area3D and stack is Area3D, "Small cash no longer uses unstable paper-thin rigid bodies")
	actor.position = Vector3(5.7, 0, -4.6)
	actor.camera.look_at(note.global_position)
	await physics_frame
	actor._request_interaction()
	_check(actor.pocket_cash == note.cash_amount, "E pockets a note through the normal interaction path")
	_check(actor.loot_carrier.held_loot == null and not actor._is_carrying and actor._reach_time == 0.0,
		"Pocket cash never takes the two-handed carry slot")
	_check(not note.visible and note.collision_layer == 0, "Collected cash stops rendering and intercepting interaction rays")
	_check(not note.interact(actor) and actor.pocket_cash == note.cash_amount, "Repeated requests cannot duplicate cash")
	actor.position.x = 10.0
	_check(not stack.interact(actor), "Cash cannot be pocketed from outside reach")
	actor.position = Vector3(5.3, 0, -4.6)
	actor.camera.look_at(stack.global_position)
	actor._safe_carrying = true
	_check(not stack.interact(actor), "Carrying a safe leaves no free hand to pocket cash")
	actor._safe_carrying = false
	var wall := StaticBody3D.new()
	var wall_collision := CollisionShape3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(0.8, 1.0, 0.15)
	wall_collision.shape = wall_shape
	wall.add_child(wall_collision)
	wall.position = Vector3(5.3, 1.1, -5.4)
	world.add_child(wall)
	await physics_frame
	_check(not stack.interact(actor), "Solid geometry blocks pocket collection")
	wall.queue_free()
	await physics_frame
	actor._request_interaction()
	_check(actor.pocket_cash == note.cash_amount + stack.cash_amount, "A small bundle uses the same pocket flow")
	for frame: int in range(120):
		await physics_frame
	_check(note.global_position == original, "Collected cash has no jittering or falling simulation")
	actor.apply_weapon_damage(1000, "head")
	_check(actor.pocket_cash == 0 and note.visible and stack.visible, "Death returns unsecured pocket cash to its sources")
	_check(not note.interact(actor), "Dead actors cannot collect cash")
	_check(world.restart_round(), "Room restart remains available after death")
	await process_frame
	await physics_frame
	note = world.get_node("Props/MoneyDisplay/BanknoteSingle") as LooseCashPickup
	_check(actor.pocket_cash == 0 and note.collector_peer_id == 0, "Restart clears pockets and replenishes cash")
	actor.position = Vector3(5.7, 0, -4.6)
	actor.camera.look_at(note.global_position)
	await physics_frame
	_check(note.interact(actor), "Fresh cash can be collected after restarting")
	world.return_pocket_cash(actor)
	_check(actor.pocket_cash == 0 and note.visible, "Disconnect recovery returns cash without inventing a reward")
	current_scene = null
	actor = null
	note = null
	stack = null
	world.queue_free()
	await process_frame
	await process_frame
	print("Loose cash smoke: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)
