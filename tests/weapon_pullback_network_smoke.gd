extends SceneTree
## Run two processes with -- --tuck-host and -- --tuck-client.

const PORT := 17953


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := "--tuck-host" in OS.get_cmdline_user_args()
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(world)
	current_scene = world
	await process_frame
	# Use an isolated floor and a solid wall just beyond the player capsules.
	_add_box(world, Vector3(40, -0.25, 2), Vector3(8, 0.5, 8))
	_add_box(world, Vector3(40, 1.5, -0.42), Vector3(8, 3, 0.1))
	var error := world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	var equipped := false
	var saw_tuck := false
	var cleared := false
	var backed_away := false
	for frame in 480:
		if error != OK:
			break
		await create_timer(0.016).timeout
		if world._peer_players.size() != 2:
			continue
		var guest: CharacterBody3D
		for peer: int in world._peer_players:
			if peer != 1:
				guest = world._peer_players[peer]
		var owner: CharacterBody3D = world._peer_players[1]
		if host and not equipped:
			owner.position = Vector3(39, 0, 0)
			guest.position = Vector3(41, 0, 0)
			world.get_node("Props/WeaponWall/AR15Pickup").interact(owner)
			world.get_node("Props/WeaponWall/PistolPickup").interact(guest)
			equipped = true
		var observer_model: PistolBodyAim = guest._body_pistol_aim if host else owner._body_ar15_aim
		var rig := observer_model.get_skeleton()
		# Sample the final joints while the skeleton modifiers are applied.
		await rig.skeleton_updated
		var chest := rig.get_bone_global_pose(rig.find_bone(&"Chest")).origin
		var folded := true
		var forward_reach := 0.0
		for side: String in ["Right", "Left"]:
			var wrist := rig.get_bone_global_pose(rig.find_bone(side + "Hand")).origin
			var elbow := rig.get_bone_global_pose(rig.find_bone(side + "LowerArm")).origin
			folded = folded and chest.distance_to(wrist) < 0.29 and wrist.y - elbow.y > 0.04
			forward_reach = maxf(forward_reach, wrist.z - chest.z)
		if observer_model.active and observer_model.pullback > 0.7 and folded:
			saw_tuck = true
		if host and saw_tuck and not backed_away and owner.weapon_pullback > 0.7:
			await create_timer(0.4).timeout
			owner.position.z = 2.0
			guest.position.z = 2.0
			backed_away = true
		if saw_tuck and observer_model.active and observer_model.pullback < 0.01 and forward_reach > 0.30:
			cleared = true
			await create_timer(0.5 if host else 0.25).timeout
			break
	var passed := saw_tuck and cleared
	print("Remote weapon tuck and release (%s): %s" % ["host" if host else "guest", "PASS" if passed else "FAIL"])
	world.leave_session(false)
	world.queue_free()
	await process_frame
	quit(0 if passed else 1)


func _add_box(world: Node3D, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	body.position = center
	world.add_child(body)
