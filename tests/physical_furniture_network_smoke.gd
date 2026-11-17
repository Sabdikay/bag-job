extends SceneTree
## Run in two Godot processes with -- --furniture-host and -- --furniture-client.

const PORT: int = 17959


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var host := "--furniture-host" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	var world := current_scene as NetworkWorld
	var chair := world.get_node("Props/Furniture/Chair") as PhysicalFurniture
	var cabinet := world.get_node("Props/Furniture/DisplayCase") as PhysicalFurniture
	var local_host := world.get_node("TestPlayer") as CharacterBody3D
	local_host.set_physics_process(false)
	var start := chair.global_position
	var error := world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	if error != OK:
		push_error("Could not start furniture ENet test: %s" % error_string(error))
		quit(1)
		return
	var guest: CharacterBody3D
	var connected_ticks: int = 0
	var sent_grab: bool = false
	var sent_throw: bool = false
	var saw_carry: bool = false
	var saw_throw: bool = false
	var sent_drag: bool = false
	var saw_drag: bool = false
	var saw_exclusive: bool = false
	var saw_release: bool = false
	var drag_tick: int = 0
	var cabinet_start := cabinet.global_position
	for tick in 720:
		await physics_frame
		if host and saw_drag and not is_instance_valid(guest):
			if cabinet.active_grip < 0:
				local_host.global_position = cabinet.global_position + Vector3(0, 0.015, 0.88)
				var shape := cabinet.get_node("Collision") as CollisionShape3D
				(local_host.get_node("Camera3D") as Camera3D).look_at(shape.global_position)
				local_host.call("_request_interaction")
				saw_release = cabinet.is_held_by(local_host)
				if saw_release:
					break
			continue
		if guest == null:
			for actor: CharacterBody3D in world._peer_players.values():
				if actor.owner_peer_id != 1:
					guest = actor
					guest.set_physics_process(false)
					if host:
						guest.global_position = start + Vector3(0, 0.02, 0.88)
					break
			if guest == null:
				continue
		connected_ticks += 1
		if host:
			if chair.is_held_by(guest):
				saw_carry = true
			if saw_throw and drag_tick == 0:
				drag_tick = connected_ticks
				guest.global_position = cabinet_start + Vector3(0, 0.015, 0.91)
				guest.velocity = Vector3.ZERO
			if cabinet.is_held_by(guest):
				if not saw_exclusive:
					local_host.global_position = cabinet.global_position + Vector3(0, 0.015, -0.88)
					var shape := cabinet.get_node("Collision") as CollisionShape3D
					(local_host.get_node("Camera3D") as Camera3D).look_at(shape.global_position)
					local_host.call("_request_interaction")
					saw_exclusive = cabinet.is_held_by(guest)
				guest.call("_simulate_server_movement", 1.0 / 60.0)
				saw_drag = saw_drag or cabinet.global_position.distance_to(cabinet_start) > 0.20
		else:
			if connected_ticks == 35:
				var body_shape := chair.get_node("Collision") as CollisionShape3D
				var camera := guest.get_node("Camera3D") as Camera3D
				var toward := body_shape.global_position - camera.global_position
				world.submit_player_input(Vector2.ZERO, false, false, 0.0,
					atan2(toward.y, absf(toward.z)))
			if connected_ticks == 46:
				world.request_interaction(chair)
				sent_grab = true
			if chair.hold_mode == PhysicalFurniture.Mode.CARRY and not sent_throw:
				var relative_path: NodePath = guest.get("furniture_path")
				saw_carry = guest.get_node_or_null(relative_path) == chair and chair.hand_grip(true) != null
				if saw_carry:
					world.request_throw()
					sent_throw = true
			if saw_throw and not sent_drag and guest.global_position.distance_to(cabinet_start) < 1.3:
				if drag_tick == 0:
					drag_tick = connected_ticks
					var shape := cabinet.get_node("Collision") as CollisionShape3D
					var camera := guest.get_node("Camera3D") as Camera3D
					var toward := shape.global_position - camera.global_position
					world.submit_player_input(Vector2.ZERO, false, false, 0.0, atan2(toward.y, absf(toward.z)))
				elif connected_ticks == drag_tick + 10:
					world.request_interaction(cabinet)
					sent_drag = true
			if sent_drag and cabinet.hold_mode == PhysicalFurniture.Mode.DRAG:
				world.submit_player_input(Vector2(0, 1), false, false, 0.0, 0.0)
				if cabinet.global_position.distance_to(cabinet_start) > 0.34:
					var path: NodePath = guest.get("furniture_path")
					saw_drag = guest.get_node_or_null(path) == cabinet and cabinet.hand_grip(false) != null
					if saw_drag:
						break
		var moved := chair.global_position.distance_to(start) > 0.20
		var released := chair.hold_mode == PhysicalFurniture.Mode.THROW and chair.active_grip < 0
		if saw_carry and moved and released:
			saw_throw = true
	var passed := saw_carry and saw_throw and saw_drag
	passed = passed and (saw_exclusive and saw_release if host else sent_grab and sent_throw and sent_drag)
	world.leave_session(false)
	print("Furniture ENet %s: %s (carry=%s throw=%s drag=%s exclusive=%s reconnectable=%s)" % [
		"host" if host else "client", "PASS" if passed else "FAIL",
		saw_carry, saw_throw, saw_drag, saw_exclusive, saw_release
	])
	quit(0 if passed else 1)
