extends SceneTree

const PlayerSettings := preload("res://scripts/game_settings.gd")

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var room := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	# The body animation assertions below use the authored CoolGuy rifle rig.
	var settings := root.get_node("GameSettings") as PlayerSettings
	var preferred_avatar := settings.player_avatar
	settings.player_avatar = PlayerSettings.Avatar.COOL_GUY
	root.add_child(room)
	current_scene = room
	await process_frame
	room.play_offline()
	settings.player_avatar = preferred_avatar
	var player := room.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var camera := player.get_node("Camera3D") as Camera3D
	var pickup := room.get_node("Props/WeaponWall/AR15Pickup") as PistolPickup
	var rifle := pickup.weapon as HK416Weapon
	var hk416 := room.get_node("Props/WeaponWall/HK416Pickup/Weapon") as HK416Weapon
	_check(rifle.kind == PistolWeapon.Kind.AR15 and rifle.profile.weapon_id == &"ar15",
		"AR-15 keeps its weapon identity and profile")
	var original_mesh := "res://assets/weapons/cartoon_ar15/cartoon_ar15.glb"
	_check(rifle.model.get_node("Model").scene_file_path == original_mesh
		and rifle.model.module_mask == 0 and rifle.motion.recoil_scale == Vector2.ONE,
		"The stand uses the original AR-15 with iron sights and stock recoil")
	var pistol := room.get_node("Props/WeaponWall/PistolPickup") as PistolPickup
	var mount := camera.get_node("PistolMount") as PistolAim
	player.call("server_interact", pickup)
	_check(not pickup.taken, "The host rejects the rifle pickup from across the room")
	player.position = pickup.global_position + Vector3(0.0, -1.0, 1.15)
	camera.look_at(pickup.global_position + Vector3.UP * 0.06)
	await physics_frame
	var interaction_ray := camera.get_node("InteractionRay") as RayCast3D
	interaction_ray.force_raycast_update()
	_check(interaction_ray.get_collider() == pickup, "The player's interaction ray sees the rifle on the wall")
	player.call("_request_interaction")
	_check(pickup.taken and rifle.get_parent() == mount, "The normal interaction equips the rifle")
	if not pickup.taken:
		quit(1)
		return
	_check(pistol.interact(player) and pistol.taken and pickup.taken, "Picking up the pistol retains the rifle")
	player.server_select_quick_slot(1)
	await create_timer(0.52).timeout
	_check(rifle.is_active() and rifle.ammo == AR15Weapon.MAGAZINE_SIZE, "The equipped rifle has a full magazine")
	var animator: AnimationPlayer = player._character_animation_player
	await process_frame
	await process_frame
	_check(animator.current_animation == &"ar15/Idle", "Equipping uses the authored rifle stance")
	var crosshair := room.get_node("HUD/Overlay/Crosshair") as Control
	_check(not crosshair.visible, "Drawing the rifle hides the interaction crosshair")
	player.set("locomotion_animation", &"Walk_loop")
	await process_frame
	await process_frame
	_check(animator.current_animation == &"ar15/Walk" and is_equal_approx(animator.current_animation_length, 1.2),
		"Moving uses the authored 1.2-second rifle walk")
	var body := player.find_child("BodyAR15", true, false) as BoneAttachment3D
	_check(body.get_node("CartoonAR15").is_visible_in_tree()
		and body.get_node("CartoonAR15/Model").scene_file_path == original_mesh
		and not body.get_node("HK416").is_visible_in_tree(),
		"The full body displays the original AR-15")
	await _check_body_grip(body)
	await _check_view_grip(camera, rifle, "free aim")
	mount.apply_look(Vector2(1.0, -1.0), false)
	await _check_view_grip(camera, rifle, "transient free aim")
	mount.update_pose(0.75, false)
	await _check_view_grip(camera, rifle, "limited free aim")

	player.global_position = Vector3(-6.2, 0.0, -3.0)
	player.call("_apply_look_delta", Vector2(0.0, -float(player.get("_look_pitch"))))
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
	officer.global_position += camera.global_position - camera.global_basis.z * 2.8 - torso_center
	await physics_frame
	await physics_frame
	rifle.pull_trigger()
	rifle.release_trigger()
	await physics_frame
	await physics_frame
	_check(rifle.ammo == AR15Weapon.MAGAZINE_SIZE - 1, "A semi-auto tap consumes one round")
	_check(rifle.shot_audio.playing and rifle.shot_audio.stream.resource_path == "res://assets/audio/ar15/ar15_shot.wav",
		"A shot plays the supplied AR-15 audio")
	_check(flash.visible and recoil.position.z > 0.0, "The shot triggers a flash and recoil")
	var casing := room.get_node_or_null("AR15ShellCasing") as RigidBody3D
	_check(casing != null and casing.linear_velocity.dot(camera.global_basis.x) > 1.0,
		"The rifle casing clears the sights to the right")
	_check(hits == [torso.body_part] and is_equal_approx(float(officer.call("get_health")), health_before - rifle.profile.base_damage),
		"The rifle damages the NPC torso under the camera aim point")
	_check(torso.get_child_count() > 1, "The rifle attaches the new injury effect to the NPC")
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		room.get_node("HUD").hide()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://reports/ar15/rifle-shot.png")
	await _check_view_grip(camera, rifle, "hip-fire recoil")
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
	var visible_wall := MeshInstance3D.new()
	var surface := BoxMesh.new()
	surface.size = slab.size
	visible_wall.mesh = surface
	wall.add_child(visible_wall)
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
	await create_timer(AR15Weapon.RELOAD_DURATION + 0.05).timeout
	_check(rifle.ammo == AR15Weapon.MAGAZINE_SIZE, "Reload restores the magazine")
	_check(rifle.toggle_fire_mode() == "AUTO", "The fire mode switches to automatic")
	var burst_ticks: Array[int] = []
	var record_shot := func(_ammo: int, _capacity: int) -> void:
		burst_ticks.append(Engine.get_physics_frames())
	rifle.ammo_changed.connect(record_shot)
	rifle.pull_trigger()
	await create_timer(0.97).timeout
	rifle.release_trigger()
	rifle.ammo_changed.disconnect(record_shot)
	var expected_ticks := (burst_ticks.size() - 1) * Engine.physics_ticks_per_second * 60.0 / 800.0
	_check(burst_ticks.size() >= 12 and absf(burst_ticks.back() - burst_ticks.front() - expected_ticks) <= 1.0,
		"Automatic fire averages 800 rounds per minute across physics ticks")
	var remaining := rifle.ammo
	await create_timer(0.17).timeout
	_check(remaining <= AR15Weapon.MAGAZINE_SIZE - 3 and remaining == rifle.ammo,
		"Automatic fire cycles while held and stops on release")
	await _check_spray(room, player, camera, mount, rifle, muzzle)
	await _check_module_models(player, camera, rifle, hk416)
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


func _check_spray(room: NetworkWorld, player: CharacterBody3D, camera: Camera3D, mount: PistolAim,
		rifle: AR15Weapon, muzzle: Marker3D) -> void:
	player.set_process(false)
	player.global_position = Vector3(-6.2, 0.0, -3.0)
	camera.rotation = Vector3.ZERO
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(2.2, 2.4, 0.10)
	collision.shape = slab
	wall.add_child(collision)
	var visible_wall := MeshInstance3D.new()
	var surface := BoxMesh.new()
	surface.size = slab.size
	visible_wall.mesh = surface
	wall.add_child(visible_wall)
	room.add_child(wall)
	wall.global_position = camera.to_global(Vector3(0.0, 0.15, -2.1))
	await physics_frame
	await physics_frame
	var impact_pool: Array[MeshInstance3D] = rifle.get("_impact_pool")
	var ads_climb := 0.0
	for aiming: bool in [true, false]:
		rifle.restore_travel_state(PistolWeapon.TravelState.new(PistolWeapon.Kind.AR15, AR15Weapon.MAGAZINE_SIZE, true))
		mount.reset_aim()
		mount.update_pose(2.0, aiming)
		var impact_start: int = rifle.get("_impact_index")
		var impacts: Array[Vector3] = []
		var visible_pitch: Array[float] = []
		rifle.pull_trigger()
		for frame in 90:
			await physics_frame
			mount.update_pose(1.0 / 60.0, aiming)
			var fired := AR15Weapon.MAGAZINE_SIZE - rifle.ammo
			if fired > impacts.size():
				var mark := impact_pool[(impact_start + impacts.size()) % impact_pool.size()]
				impacts.append(camera.to_local(mark.global_position))
				visible_pitch.append(camera.global_basis.y.dot(-muzzle.global_basis.z))
			if impacts.size() == 15:
				break
		rifle.release_trigger()
		var label := "ADS" if aiming else "Hip fire"
		_check(impacts.size() == 15, "%s fires a 15-shot test burst" % label)
		if impacts.size() == 15:
			var climb := impacts[9].y - impacts[0].y
			var left := impacts[0].x - impacts[5].x
			var right := impacts[12].x - impacts[0].x
			_check(impacts.all(func(impact: Vector3) -> bool: return absf(impact.z + 2.044) < 0.02),
				"%s puts all test rounds into the wall" % label)
			_check(climb > 0.090 and climb < 0.135 and left > 0.015 and right > 0.015,
				"%s wall impacts climb and sweep in both directions (%.3f m up, %.3f m left, %.3f m right)" % [label, climb, left, right])
			if aiming:
				ads_climb = climb
			else:
				_check(absf(climb - ads_climb) < 0.005, "Hip fire and ADS have the same impact climb")
			_check(visible_pitch[9] > visible_pitch[0] + 0.030,
				"%s barrel rises along with the spray" % label)
			await create_timer(0.38).timeout
			var recovery_index: int = rifle.get("_impact_index")
			rifle.pull_trigger()
			rifle.release_trigger()
			await physics_frame
			await physics_frame
			_check(camera.to_local(impact_pool[recovery_index].global_position).distance_to(impacts[0]) < 0.005,
				"%s returns the next shot to the opening point after a pause" % label)
	wall.queue_free()
	mount.reset_aim()
	player.set_process(true)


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


func _check_module_models(player: CharacterBody3D, camera: Camera3D, rifle: HK416Weapon, hk416: HK416Weapon) -> void:
	var parts := {
		HK416Model.Module.HOLOGRAPHIC: ^"MountParts/HolographicSight",
		HK416Model.Module.REFLEX: ^"ReflexSight",
		HK416Model.Module.ACOG: ^"ACOG",
		HK416Model.Module.SCOPE_2X: ^"Scope2X",
		HK416Model.Module.FOREGRIP: ^"MountParts/VerticalForegrip",
		HK416Model.Module.ANGLED_GRIP: ^"AngledForegrip",
		HK416Model.Module.HAND_STOP: ^"HandStop",
		HK416Model.Module.SUPPRESSOR: ^"Suppressor",
		HK416Model.Module.MUZZLE_BRAKE: ^"MuzzleBrake",
		HK416Model.Module.COMPENSATOR: ^"Compensator",
		HK416Model.Module.FLASH_HIDER: ^"FlashHider",
	}
	for flag: int in parts:
		player.server_set_weapon_module(flag, true)
		var path: NodePath = parts[flag]
		var part := rifle.model.get_node(path) as Node3D
		var body_part := player._body_rifle_model.get_node(path) as Node3D
		_check(part.is_visible_in_tree() and body_part.is_visible_in_tree()
			and part.transform.is_equal_approx(body_part.transform), "%s fits both views" % path)
		if flag & HK416Model.MUZZLES:
			var tip := part.get_node("Tip") as Marker3D
			_check(rifle._muzzle.global_position.is_equal_approx(tip.global_position),
				"%s places the muzzle marker at its tip" % path)
		if flag & HK416Model.GRIPS:
			await _check_view_grip(camera, rifle, String(part.name))
		player.server_set_weapon_module(flag, false)
		_check(not part.visible and not body_part.visible, "%s can be removed" % path)
	_check(rifle.model.module_mask == 0 and hk416.model.module_mask == HK416Model.STANDARD,
		"Removing AR-15 modules restores its default and leaves the other loadout independent")


func _check_body_grip(body: BoneAttachment3D) -> void:
	var skeleton := body.get_parent() as Skeleton3D
	var model := body.get_node("CartoonAR15") as HK416Model
	var support := model.get_node("LeftHandGrip") as Marker3D
	var errors: Array[float] = []
	skeleton.skeleton_updated.connect(func() -> void:
		var right := skeleton.get_bone_global_pose(skeleton.find_bone(&"RightHand"))
		var left := skeleton.get_bone_global_pose(skeleton.find_bone(&"LeftHand"))
		errors.append((right * model.transform * support.position).distance_to(left.origin))
	, CONNECT_ONE_SHOT)
	await process_frame
	await process_frame
	_check(not errors.is_empty() and errors[0] < 0.015, "The rifle walk keeps the support hand on the handguard (%s)" % [errors])


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
