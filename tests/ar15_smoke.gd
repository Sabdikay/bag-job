extends SceneTree

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var room := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(room)
	current_scene = room
	await process_frame
	room.play_offline()
	var player := room.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var camera := player.get_node("Camera3D") as Camera3D
	var pickup := room.get_node("Props/MiddleDisplay/AR15Pickup") as PistolPickup
	var rifle := pickup.weapon as AR15Weapon
	var pistol := room.get_node("Props/PistolStand") as PistolPickup
	var mount := camera.get_node("PistolMount") as PistolAim
	player.call("server_interact", pickup)
	_check(not pickup.taken, "The host rejects the rifle pickup from across the room")
	player.position = pickup.global_position + Vector3(0.0, -1.0, 1.15)
	camera.look_at(pickup.global_position + Vector3.UP * 0.06)
	await physics_frame
	var interaction_ray := camera.get_node("InteractionRay") as RayCast3D
	interaction_ray.force_raycast_update()
	_check(interaction_ray.get_collider() == pickup, "The player's interaction ray sees the rifle on the plinth")
	player.call("_request_interaction")
	_check(pickup.taken and rifle.get_parent() == mount, "The normal interaction equips the rifle")
	if not pickup.taken:
		quit(1)
		return
	_check(not pistol.interact(player) and not pistol.taken, "A second pickup leaves the equipped rifle and pistol stand intact")
	_check(rifle.is_active() and rifle.ammo == AR15Weapon.MAGAZINE_SIZE, "The equipped rifle has a full magazine")
	var animator := player.find_child("AnimationPlayer", true, false) as AnimationPlayer
	await process_frame
	await process_frame
	_check(animator.current_animation == &"ar15/Idle", "Equipping uses the authored rifle stance")
	player.set("locomotion_animation", &"Walk_loop")
	await process_frame
	await process_frame
	_check(animator.current_animation == &"ar15/Walk" and is_equal_approx(animator.current_animation_length, 1.2),
		"Moving uses the authored 1.2-second rifle walk")
	var body := player.find_child("BodyAR15", true, false) as BoneAttachment3D
	_check(body.visible and not (player.find_child("BodyPistol", true, false) as Node3D).visible,
		"The full body displays the equipped weapon")
	await _check_body_grip(body)
	await _check_view_grip(camera, rifle, "free aim")
	mount.apply_look(Vector2(1.0, -1.0), false)
	await _check_view_grip(camera, rifle, "transient free aim")
	mount.update_pose(0.75, false)
	await _check_view_grip(camera, rifle, "limited free aim")

	player.global_position = Vector3(-6.2, 0.0, -3.0)
	camera.rotation = Vector3.ZERO
	player.set("locomotion_animation", &"Idle_loop")
	mount.reset_aim()
	player.set_process(false)
	mount.update_pose(1.0, true)
	var hands := camera.get_node("PistolHands") as PistolHands
	hands.follow(rifle)
	await _check_view_grip(camera, rifle, "ADS")
	var sight := camera.to_local(rifle.iron_sight.global_position)
	_check(Vector2(sight.x, sight.y).length() < 0.001, "Aiming centers the rifle sights")
	for frame in 8:
		mount.apply_look(Vector2(0.08, 0.06), true)
		mount.update_pose(1.0 / 60.0, true)
	var offset := mount.get_aim_offset()
	sight = camera.to_local(rifle.iron_sight.global_position)
	_check(offset.x < -0.02 and offset.y < -0.02 and Vector2(sight.x, sight.y).length() > 0.008,
		"The rifle barrel and sights lag behind a fast diagonal ADS turn")
	hands.follow(rifle)
	await _check_view_grip(camera, rifle, "ADS during a turn")
	for frame in 45:
		mount.update_pose(1.0 / 60.0, true)
	sight = camera.to_local(rifle.iron_sight.global_position)
	_check(Vector2(sight.x, sight.y).length() < 0.001, "The rifle sights return to center after the turn")
	mount.reset_aim()
	player.set_process(true)
	var muzzle := rifle.find_child("Muzzle", true, false) as Marker3D
	var flash := muzzle.get_node("Flash") as AR15MuzzleFlash
	var recoil := rifle.get_node("Recoil") as Node3D
	var hits: Array[String] = []
	rifle.hit_confirmed.connect(func(part: String) -> void: hits.append(part))
	var officer := room.get_node("Officer") as Node3D
	officer.set_process(false)
	(officer.find_child("AnimationPlayer", true, false) as AnimationPlayer).pause()
	officer.rotation = Vector3.ZERO
	(officer.get_node("DamageHitboxes") as HumanoidHitboxController).sync_hitboxes()
	var torso := officer.get_node("DamageHitboxes/UpperTorso") as DamageHitbox
	var torso_shape := torso.get_node("Shape") as CollisionShape3D
	var health_before: float = officer.call("get_health")
	var torso_center: Vector3 = torso_shape.global_transform * torso_shape.shape.get_debug_mesh().get_aabb().get_center()
	officer.global_position += muzzle.global_position - muzzle.global_basis.z * 2.8 - torso_center
	await physics_frame
	await physics_frame
	rifle.pull_trigger()
	rifle.release_trigger()
	await physics_frame
	await physics_frame
	_check(rifle.ammo == AR15Weapon.MAGAZINE_SIZE - 1, "A semi-auto tap consumes one round")
	_check(flash.visible and recoil.position.z > 0.0, "The shot triggers a flash and recoil")
	_check(hits == [torso.body_part] and is_equal_approx(float(officer.call("get_health")), health_before - 20.0 * torso.damage_multiplier),
		"The rifle damages the new NPC torso hitbox along the muzzle line")
	_check(torso.get_child_count() > 1, "The rifle attaches the new injury effect to the NPC")
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		room.get_node("HUD").hide()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://reports/ar15/rifle-shot.png")
	await create_timer(0.18).timeout
	_check(not flash.visible and absf(recoil.position.z) < 0.015, "Flash clears and the recoil spring is settling")
	await create_timer(0.35).timeout
	_check(recoil.position.length() < 0.001, "The recoil spring returns the rifle to rest")

	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(0.8, 0.8, 0.10)
	collision.shape = slab
	wall.add_child(collision)
	room.add_child(wall)
	wall.global_position = muzzle.global_position + muzzle.global_basis.z * 0.23
	await physics_frame
	await physics_frame
	rifle.pull_trigger()
	rifle.release_trigger()
	await create_timer(0.17).timeout
	_check(hits.size() == 1 and rifle.ammo == AR15Weapon.MAGAZINE_SIZE - 2,
		"Cover stops damage even when the muzzle extends past it")
	wall.queue_free()

	rifle.reload()
	await create_timer(0.85).timeout
	_check(rifle.ammo == AR15Weapon.MAGAZINE_SIZE, "Reload restores the magazine")
	_check(rifle.toggle_automatic(), "The fire mode switches to automatic")
	rifle.pull_trigger()
	await create_timer(0.39).timeout
	rifle.release_trigger()
	var remaining := rifle.ammo
	await create_timer(0.17).timeout
	_check(remaining <= AR15Weapon.MAGAZINE_SIZE - 3 and remaining == rifle.ammo,
		"Automatic fire cycles while held and stops on release")
	var safe := room.get_node("Props/Safe") as CarryableSafe
	var handle := safe.get_handle(&"RightHandle")
	player.global_position = handle.global_position - Vector3.UP
	_check(safe.request_handle(player, handle), "A rifle holder can take a safe handle")
	await process_frame
	await process_frame
	_check(not mount.visible and not body.visible, "Carrying stows both rifle views")
	safe.release_carrier(player)
	await process_frame
	await process_frame
	_check(mount.visible and body.visible, "Releasing the safe restores the rifle")
	room.play_offline()
	_check(not pickup.taken and rifle.get_parent() == pickup and rifle.visible and not rifle.is_active(),
		"Leaving the session returns the rifle to the display")
	_check(pistol.interact(player), "The player can equip the pistol after returning the rifle")
	room.play_offline()
	room.queue_free()
	await process_frame
	print("AR-15 smoke check: %s" % ("PASS" if _failures == 0 else "%d FAILURES" % _failures))
	quit(0 if _failures == 0 else 1)


func _check_view_grip(camera: Camera3D, rifle: AR15Weapon, mode: String) -> void:
	var hands := camera.get_node("PistolHands") as PistolHands
	var skeleton := hands.get_node("Skeleton3D") as Skeleton3D
	var errors: Array[float] = []
	skeleton.skeleton_updated.connect(func() -> void:
		for side in ["Right", "Left"]:
			var wrist := skeleton.find_bone(side + "Hand")
			var marker := rifle.right_hand_grip if side == "Right" else rifle.left_hand_grip
			errors.append(skeleton.to_global(skeleton.get_bone_global_pose(wrist).origin).distance_to(marker.global_position))
	, CONNECT_ONE_SHOT)
	await process_frame
	await process_frame
	_check(errors.size() == 2 and errors.max() < 0.015, "Both first-person wrists reach the rifle grips in %s (%s)" % [mode, errors])


func _check_body_grip(body: BoneAttachment3D) -> void:
	var skeleton := body.get_parent() as Skeleton3D
	var model := body.get_node("CartoonAR15") as Node3D
	var support := model.get_node("LeftHandGrip") as Marker3D
	var errors: Array[float] = []
	skeleton.skeleton_updated.connect(func() -> void:
		var right := skeleton.get_bone_global_pose(skeleton.find_bone(&"RightHand"))
		var left := skeleton.get_bone_global_pose(skeleton.find_bone(&"LeftHand"))
		errors.append((right * model.transform * support.position).distance_to(left.origin))
	, CONNECT_ONE_SHOT)
	await process_frame
	await process_frame
	_check(not errors.is_empty() and errors[0] < 0.015, "The baked walk keeps the support hand on the fore-end (%s)" % [errors])


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
