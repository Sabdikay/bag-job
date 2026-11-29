extends SceneTree

var failures: int = 0
var player: CharacterBody3D
var station: CashPackingStation


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	station = (load("res://scenes/objects/cash_packing_station.tscn") as PackedScene).instantiate() as CashPackingStation
	world.add_child(station)
	player = (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
	world.add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	player.position = Vector3(-0.45, 0, 1.9)
	var bag := station.get_node("Duffel") as CarryableLoot
	var bag_id: int = bag.get_instance_id()
	_aim_at_cash()
	await physics_frame
	_check(player.interaction_ray.get_collider() == station, "Cash is reachable through the real interaction ray")
	_check(not bag.can_pick_up(player, player.camera), "Empty duffel cannot be taken")
	player.server_interact(station)
	_check(station.stage_progress == 0.0, "A tap does not instantly pack cash")
	await _work(45)
	_check(station.packed_batches == 0 and station.stage_progress > 0.6, "Holding E advances host progress")
	_release()
	_check(station.stage_progress == 0.0, "Releasing cancels only the unfinished load")
	await _work(75)
	_check(station.packed_batches == 1 and station.stage_progress > 0.1, "A full load commits a checkpoint")
	_release()
	_check(station.packed_batches == 1 and station.stage_progress == 0.0, "Committed cash survives an interruption")
	await _work(10)
	player.camera.look_at(Vector3(10, 2, 1.9))
	player._update_cash_packing(1.0 / 60.0)
	_check(station.operator_peer_id == 0 and station.stage_progress == 0.0, "Looking away cancels work")
	_aim_at_cash()
	await _work(10)
	player._packing_input_ms -= 500
	player._update_cash_packing(1.0 / 60.0)
	_check(station.operator_peer_id == 0, "Stale held input times out")
	player.position.z = 6.0
	_feed_input()
	_check(not station.work(player, 1.0 / 60.0), "Out-of-reach requests cannot advance packing")
	player.position.z = 1.9
	_aim_at_cash()
	var wall := StaticBody3D.new()
	var wall_collision := CollisionShape3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(2, 2, 0.2)
	wall_collision.shape = wall_shape
	wall.position = Vector3(0, 1, 0.9)
	wall.add_child(wall_collision)
	world.add_child(wall)
	await physics_frame
	_feed_input()
	_check(not station.work(player, 1.0 / 60.0), "A solid wall blocks cash packing")
	wall.queue_free()
	await physics_frame
	_check(not station.work(player, NAN), "Invalid elapsed time cannot corrupt progress")
	await _work(10)
	var other := (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
	other.owner_peer_id = 2
	world.add_child(other)
	other.set_process(false)
	other.set_physics_process(false)
	other.position = Vector3(0.3, 0, 1.9)
	other.camera.look_at(station.global_position + Vector3(-0.45, 1.0, 0))
	other.set_server_input(Vector2.ZERO, false, false, 0.0, other.camera.rotation.x, Vector2.ZERO, false, true)
	other.camera.look_at(station.global_position + Vector3(-0.45, 1.0, 0))
	var before: float = station.stage_progress
	_check(not station.work(other, 1.0 / 60.0) and station.stage_progress == before,
		"A second player cannot accelerate or steal an occupied duffel")
	_release()
	_check(station.work(other, 1.0 / 60.0), "A teammate can resume after release")
	other.queue_free()
	await physics_frame
	await physics_frame
	_check(station.operator_peer_id == 0, "Disconnecting operator releases the station")
	await _work(185)
	_check(station.packed_batches == 4 and not station.sealed, "Packed loads still require the zipper")
	_release()
	_check(station.packed_batches == 4 and station.stage_progress == 0.0 and bag.freeze,
		"Cancelling the zipper preserves cash but keeps the bag locked")
	await _work(60)
	_check(station.packed_batches == 4 and station.sealed, "Four loads and the zipper complete packing")
	await physics_frame
	_check(not bag.freeze and bag.collision_layer == CarryableLoot.PHYSICS_LAYER, "Sealed duffel becomes physical loot")
	_check(bag.get_instance_id() == bag_id and station.find_children("*", "RigidBody3D", true, false).size() == 1, "Packing reuses exactly one bag")
	_feed_input()
	_check(not station.work(player, 0.05), "Completion is idempotent")
	player.camera.look_at(bag.global_position)
	await physics_frame
	_check(player.loot_carrier.try_interact(bag), "Packed duffel uses normal physical pickup")
	_check(bag.has_hand_grips() and player.get_node_or_null(player.hand_loot_path) == bag,
		"Packed duffel selects the shared two-handed loot grip")
	var grip_pose := bag.global_transform
	bag.global_basis = player.global_basis.rotated(Vector3.UP, PI)
	player._update_hand_ik(null, 1.0 / 60.0)
	var right_target := player.to_local(player._right_hand_target.global_position)
	var left_target := player.to_local(player._left_hand_target.global_position)
	_check(is_zero_approx(player._loot_grip_weight) and right_target.x > 0.0 and left_target.x < 0.0,
		"Reversed duffel uses the shared uncrossed approach pose")
	bag.global_transform = grip_pose

	_check(player.loot_carrier.drop(true), "Packed duffel can be thrown")
	player.camera.look_at(bag.global_position)
	bag.linear_velocity = Vector3.ZERO
	bag.angular_velocity = Vector3.ZERO
	await physics_frame
	_check(player.loot_carrier.try_interact(bag), "Packed duffel can be picked up again")
	station.reset_packing()
	await physics_frame
	_check(not station.sealed and station.packed_batches == 0 and bag.freeze, "Run reset restores the empty station")
	_check(not player.loot_carrier.has_load() and not player._hands_occupied, "Reset while held clears the player's carry presentation")
	current_scene = null
	player = null
	station = null
	bag = null
	other = null
	world.queue_free()
	await process_frame
	await process_frame
	print("Cash packing smoke: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)


func _aim_at_cash() -> void:
	player.camera.look_at(station.global_position + Vector3(-0.45, 1.02, 0))
	player.interaction_ray.force_raycast_update()


func _feed_input() -> void:
	player.set_server_input(Vector2.ZERO, false, false, player.rotation.y, player.camera.rotation.x, Vector2.ZERO, false, true)


func _release() -> void:
	player.set_server_input(Vector2.ZERO, false, false, player.rotation.y, player.camera.rotation.x)
	player._update_cash_packing(1.0 / 60.0)


func _work(frames: int) -> void:
	for frame: int in range(frames):
		_feed_input()
		player._update_cash_packing(1.0 / 60.0)
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)
