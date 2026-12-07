extends SceneTree
## Tests the authored revolver through the real player, room and travel paths.

const TEST_ROOM := "res://scenes/greybox_test_room.tscn"
const AUIREL := "res://scenes/levels/auirel.tscn"
const WALL_PICKUP := ^"Props/WeaponWall/RevolverPickup"
var _failures: int = 0
var _shots: int = 0
var _dry_fires: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file(TEST_ROOM)
	await scene_changed
	var room := current_scene as NetworkWorld
	room.play_offline()
	var player := room.get_node("TestPlayer") as CharacterBody3D
	var stand := room.get_node(WALL_PICKUP) as PistolPickup
	var weapon := stand.weapon as RevolverWeapon
	var rig := weapon.revolver
	_check(room._weapon_stands.has(stand) and rig.global_basis.get_scale().is_equal_approx(Vector3.ONE),
		"The wall mount registers the pickup and displays the original size")
	_check(weapon.profile.weapon_id == &"revolver" and weapon.profile.caliber == ".357 Magnum"
		and weapon.profile.base_damage == 44.0 and CartoonRevolver.CAPACITY == 6 and weapon.get_available_modules() == 0,
		"The revolver has its own .357 Magnum profile, six chambers and fixed hardware")
	player.set_physics_process(false)
	var pickup_position := stand.global_position
	player.global_position = Vector3(pickup_position.x, 0.0, pickup_position.z + 1.3)
	await physics_frame
	player.camera.look_at(pickup_position)
	player._request_interaction()
	_check(stand.taken and player._pistol == weapon and player.selected_weapon_slot == player.QuickSlot.SIDEARM,
		"E equips the revolver in the shared sidearm slot")
	if player._pistol != weapon:
		quit(1)
		return
	_check(rig.global_basis.get_scale().is_equal_approx(Vector3.ONE * 1.25), "Held revolver is 25% larger")
	_check_audio(weapon)
	_check(InputMap.event_is_action(_key(KEY_2), &"quick_pistol")
		and InputMap.event_is_action(_key(KEY_3), &"quick_unarmed")
		and InputMap.event_is_action(_key(KEY_4), &"quick_grenade"), "Keys 2, 3, and 4 map to sidearms, hands, and grenades")
	_check(player.revolver_ammo == 6 and rig.live_mask == CartoonRevolver.FULL_CYLINDER,
		"Pickup starts with six visible cartridges and updates the HUD")
	for clip: StringName in CartoonRevolver.CLIPS:
		_check(rig.anim.has_animation(clip) and rig.anim.get_animation(clip).get_track_count() > 1,
			"Imported " + String(clip) + " has authored tracks")
	_check((rig.get_aim_transform().origin - rig.global_position).dot(-rig.global_basis.z) > 0.2,
		"Ballistic muzzle is near the front of the barrel")
	var smoke := weapon.muzzle_smoke
	var smoke_origins: Array[Vector3] = []
	rig.fired.connect(func(muzzle: Transform3D) -> void:
		if smoke.emitting and smoke.global_position.distance_to(muzzle.origin) < 0.001:
			smoke_origins.append(smoke.global_position))
	weapon.shot_fired.connect(func(_origin: Vector3) -> void: _shots += 1)
	rig.dry_fired.connect(func() -> void: _dry_fires += 1)
	while player.weapon_switch_phase != player.WeaponSwitch.READY:
		await process_frame
	# Keep aim clear of the empty stand so there is room to see the action.
	player.camera.look_at(player.camera.global_position + Vector3.FORWARD)
	var mount := player.pistol_mount as PistolAim
	mount.reset_aim()
	await _check_hand_fit(player, weapon, "hip grip", true)
	player.set_process(false)
	mount.update_pose(1.0, true)
	_check(absf(mount._ads_weight - 1.0) < 0.01, "Revolver mounts on the ordinary iron-sight aim path")
	var sight: Vector3 = player.camera.to_local(weapon.iron_sight.global_position)
	var front := rig.get_node("FrontSight") as Marker3D
	var blade: Vector3 = player.camera.to_local(front.global_position)
	_check(Vector2(sight.x, sight.y).length() < 0.001 and Vector2(blade.x, blade.y).length() < 0.001
		and blade.z < sight.z - 0.2, "The red front blade and rear notch line up with the center of the aimed view")
	player._pistol_hands.follow(weapon)
	await _check_hand_fit(player, weapon, "aimed grip", true)
	player.set_process(true)
	player.global_position = Vector3(-6.2, 0.0, -3.0)
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(2.4, 2.4, 0.1)
	collision.shape = slab
	wall.add_child(collision)
	# Impact marks attach to visible geometry on the test target.
	var face := MeshInstance3D.new()
	var target_mesh := BoxMesh.new()
	target_mesh.size = slab.size
	face.mesh = target_mesh
	wall.add_child(face)
	room.add_child(wall)
	wall.position = player.camera.global_position + Vector3(0, 0.2, -2.6)
	await _frames(2)
	weapon.motion._recoil_random.seed = 82
	var impact_start := weapon._impact_index
	var max_gun_turn := 0.0
	var camera_yaw_range := Vector2.ZERO
	for shot: int in range(1, 7):
		player._handle_captured_fire_press()
		for frame: int in 35:
			await process_frame
			var gun_rotation := weapon.motion.rotation
			max_gun_turn = maxf(max_gun_turn, maxf(absf(gun_rotation.y), absf(gun_rotation.z)))
			var camera_yaw := rad_to_deg(weapon.motion.get_camera_recoil_basis().get_euler().y)
			camera_yaw_range.x = minf(camera_yaw_range.x, camera_yaw)
			camera_yaw_range.y = maxf(camera_yaw_range.y, camera_yaw)
		_check(_shots == shot and rig.ammo == 6 - shot and rig.chamber == shot % 6,
			"Trigger pull %d fires once and advances exactly one chamber" % shot)
		_check(weapon._active_casings.is_empty(), "No case leaves the revolver during firing")
		_check(_visible_live_cartridges(rig) == CartoonRevolver.CAPACITY - shot
			and not rig.cartridge(rig.chamber, true).visible and rig.cartridge(rig.chamber, false).visible,
			"Shot %d replaces the live cartridge with an empty case" % shot)
	var marks := weapon._impact_pool
	var first_mark := marks[impact_start].global_position
	var last_mark := marks[(impact_start + 5) % marks.size()].global_position
	var max_lateral_shift := 0.0
	for shot: int in range(1, 6):
		var current_index := (impact_start + shot) % marks.size()
		max_lateral_shift = maxf(max_lateral_shift, absf(marks[current_index].global_position.x - first_mark.x))
	_check(weapon._impact_index == (impact_start + 6) % marks.size()
		and last_mark.y - first_mark.y > 0.25 and max_lateral_shift < 0.01,
		"Fast follow-up impacts climb %.2f m with %.1f mm maximum lateral shift"
		% [last_mark.y - first_mark.y, max_lateral_shift * 1000.0])
	_check(max_gun_turn < deg_to_rad(0.01), "Firing recoil keeps the gun free of yaw and roll")
	var max_camera_yaw := maxf(-camera_yaw_range.x, camera_yaw_range.y)
	_check(camera_yaw_range.x < -0.04 and camera_yaw_range.y > 0.04 and max_camera_yaw < 0.25,
		"The shot nudges the camera gently to either side (%+.2f to %+.2f degrees)"
		% [camera_yaw_range.x, camera_yaw_range.y])
	player._handle_captured_fire_press()
	await _frames(33)
	_check(_shots == 6 and _dry_fires == 1 and player.revolver_ammo == 0,
		"An empty cylinder plays DryFire without a hit or ammo underflow")
	_check(rig.spent_mask == CartoonRevolver.FULL_CYLINDER, "Fired chambers retain their spent cases until reload")
	var new_brass := rig.cartridge(0, true).mesh.surface_get_material(0) as BaseMaterial3D
	var fired_brass := rig.cartridge(0, false).mesh.surface_get_material(0) as BaseMaterial3D
	_check(new_brass != fired_brass and fired_brass.albedo_color.v < new_brass.albedo_color.v
		and rig.cartridge(0, false).get_aabb().size.z < rig.cartridge(0, true).get_aabb().size.z,
		"Spent cases have darkened brass and a shorter, empty profile")
	_check(smoke_origins.size() == 6 and smoke.global_position.is_equal_approx(smoke_origins.back())
		and not smoke.emitting and not smoke.local_coords,
		"Every live shot emits world-space smoke from the muzzle and dry fire leaves it alone")
	player._unhandled_input(_key(KEY_R))
	_check(rig.action == &"Reload", "R begins the authored reload")
	var spins := [0]
	rig.cylinder_spun.connect(func() -> void: spins[0] += 1)
	var wrist := weapon.get_reload_hand_target().origin
	var view: Skeleton3D = player._pistol_hands._skeleton
	var cylinder := rig.find_child("RevolverCylinder", true, false) as MeshInstance3D
	var loader := rig.find_child("SpeedLoader", true, false) as MeshInstance3D
	var clearance := [INF]
	var sample_clearance := func() -> void:
		if rig.is_reloading():
			var surface_clearance := minf(_reload_finger_clearance(view, cylinder), _reload_finger_clearance(view, loader))
			clearance[0] = minf(clearance[0], surface_clearance)
	view.skeleton_updated.connect(sample_clearance)
	await _frames(31)
	await _check_hand_fit(player, weapon, "ejector pose")
	_check(weapon._active_casings.is_empty(), "Cases stay attached until the authored ejection clears the cylinder")
	await _frames(23)
	var cases := room.get_node("Props").find_children("RevolverSpentCase*", "RigidBody3D", false, false)
	_check(cases.size() == CartoonRevolver.CAPACITY and rig.spent_mask == 0
		and weapon._active_casings.size() == cases.size(), "All six spent cases transfer once to world physics")
	var initial_height: float = cases[0].global_position.y if not cases.is_empty() else 0.0
	await _frames(12)
	if not cases.is_empty():
		_check(cases[0].global_position.y < initial_height - 0.1, "Ejected cases fall away from the camera-mounted animation")
	_check(rig.is_reloading() and weapon.get_reload_hand_weight() > 0.9
		and weapon.get_reload_hand_target().origin.distance_to(wrist) > 0.04,
		"The support hand follows a moving cylinder and speedloader target")
	_check(loader != null and loader.global_basis.get_scale().length() > 0.5,
		"Authored speedloader is visible while the support hand reaches for it")
	var loader_rounds := rig.find_child("FreshRounds", true, false) as MeshInstance3D
	var belt := preload("res://scripts/presentation/reload_handoff.gd").pocket(player._skeleton)
	_check(rig._loader_shift.length() > 0.04 and
		weapon.get_left_hand_target().origin.distance_to(belt) < 0.20 and
		loader_rounds.global_position.distance_to(loader.global_position) < 0.09,
		"The revolver draws the speedloader and its fresh cartridges together from the belt")
	await _check_hand_fit(player, weapon, "speedloader pose")
	player._handle_captured_fire_press()
	await _frames(59)
	await _check_hand_fit(player, weapon, "cylinder closing pose")
	await _frames(45)
	view.skeleton_updated.disconnect(sample_clearance)
	_check(clearance[0] >= 0.0 and clearance[0] < INF,
		"Support fingers stay outside the animated cylinder and speedloader (%.1f mm minimum)" % (clearance[0] * 1000.0))
	_check(rig.action == &"Idle" and player.revolver_ammo == 6 and _shots == 6,
		"Reload locks the cylinder and blocks firing until finished")
	_check(cases.size() == CartoonRevolver.CAPACITY and cases.all(func(node: Node) -> bool:
		var spent_case := node as RigidBody3D
		return is_instance_valid(spent_case) and spent_case.visible and spent_case.global_position.y > 0.0 and spent_case.global_position.y < 0.12
	), "All spent cases remain visible on the floor after the reload closes")
	_check(spins[0] == 1, "The cylinder spin cue fires once during reload")
	_check(weapon.motion.aim_recoil.is_zero_approx(), "Pausing between shots lets the sights settle")
	await _frames(8 * 60)
	_check(weapon._active_casings.is_empty() and cases.all(func(node: Variant) -> bool: return not is_instance_valid(node)),
		"Spent cases clean themselves up after lingering on the floor")
	player._unhandled_input(_key(KEY_F))
	await _frames(27)
	var cocked_chamber := rig.chamber
	_check(rig.action == &"Cock" and not rig.is_busy(), "F holds the hammer in the authored cocked pose")
	player._handle_captured_fire_press()
	_check(_shots == 7 and rig.chamber == cocked_chamber and rig.ammo == 5,
		"A cocked shot fires immediately without indexing twice")
	var settled_mark := marks[(impact_start + 6) % marks.size()].global_position
	_check(settled_mark.distance_to(first_mark) < 0.025, "The settled shot returns to the opening aim point")
	await _frames(5)
	weapon.clear_round_effects()
	_check(not smoke.emitting and not smoke.visible, "Reset cleanup stops active muzzle smoke")
	await _frames(33)
	var before_reload := weapon.capture_travel_state()
	weapon.reload()
	await _frames(45)
	_check(rig.is_reloading() and _visible_live_cartridges(rig) == 5 and weapon._active_casings.is_empty(),
		"Unfired rounds stay attached through the first part of the ejection stroke")
	await _frames(12)
	_check(weapon._active_casings.size() == 6 and room.get_node("Props").has_node("RevolverSpentCase")
		and room.get_node("Props").find_children("RevolverCartridge*", "RigidBody3D", false, false).size() == 5,
		"A partial reload drops five intact cartridges and one empty case")
	await _frames(42)
	_check(_visible_live_cartridges(rig) == 6 and not rig._fresh_rounds.visible,
		"The loaded rounds remain in the cylinder when the speedloader lifts away")
	weapon.clear_round_effects()
	weapon.restore_travel_state(before_reload)
	wall.queue_free()
	await _frames(33)
	await _check_inventory(player, weapon)
	print("Revolver smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _visible_live_cartridges(model: CartoonRevolver) -> int:
	var count := 0
	for index: int in CartoonRevolver.CAPACITY:
		count += int(model.cartridge(index, true).visible)
	return count


func _check_audio(weapon: RevolverWeapon) -> void:
	var cues := {
		"shot.mp3": weapon.shot_audio,
		"cock.wav": weapon.cocking_audio,
		"dry_fire.wav": weapon.dry_fire_audio,
		"reload.wav": weapon.loading_audio,
		"cylinder_spin.wav": weapon.cylinder_audio,
	}
	for cue: String in cues:
		var player := cues[cue] as AudioStreamPlayer3D
		_check(player.stream != null and player.stream.resource_path == "res://assets/audio/revolver/" + cue
			and player.bus == &"SFX", "Revolver %s uses the supplied audio on the SFX bus" % cue)


func _check_hand_fit(player: CharacterBody3D, weapon: RevolverWeapon, pose: String, check_fingers: bool = false) -> void:
	var hands: PistolHands = player._pistol_hands
	var view: Skeleton3D = hands._skeleton
	var view_errors: Array[float] = []
	var index_offsets: Array[float] = []
	var wrist_bends: Array[float] = []
	var elbow_clearance: Array[float] = []
	view.skeleton_updated.connect(func() -> void:
		var right := view.get_bone_global_pose(view.find_bone(&"RightHand"))
		var left := view.get_bone_global_pose(view.find_bone(&"LeftHand"))
		view_errors.append(view.to_global(right.origin).distance_to(hands._right_ik.target.origin))
		view_errors.append(view.to_global(left.origin).distance_to(hands._left_ik.target.origin))
		var index := view.get_bone_global_pose(view.find_bone(&"RightIndexProximal"))
		var forearm := view.get_bone_global_pose(view.find_bone(&"RightLowerArm"))
		wrist_bends.append(rad_to_deg((right.origin - forearm.origin).angle_to(right.basis.y)))
		elbow_clearance.append(right.origin.y - forearm.origin.y)
		var toward_barrel := -weapon.revolver.global_basis.z.normalized()
		index_offsets.append((view.global_basis * (index.origin - right.origin)).dot(toward_barrel))
	, CONNECT_ONE_SHOT)
	var body_model := player._body_revolver.get_child(0) as CartoonRevolver
	var body := player._body_revolver.get_parent() as Skeleton3D
	var body_errors: Array[float] = []
	body.skeleton_updated.connect(func() -> void:
		var right := body.get_bone_global_pose(body.find_bone(&"RightHand"))
		var left := body.get_bone_global_pose(body.find_bone(&"LeftHand"))
		var held := right * body_model.transform
		var support := body_model.support_wrist_in_model()
		body_errors.append(right.origin.distance_to((held * body_model.wrist_in_model(false)).origin))
		body_errors.append(left.origin.distance_to((held * support).origin))
	, CONNECT_ONE_SHOT)
	await process_frame
	await process_frame
	_check(view_errors.size() == 2 and view_errors.max() < 0.015, "First-person wrists reach the " + pose)
	_check(not elbow_clearance.is_empty() and elbow_clearance[0] > 0.02, "The firing elbow stays below the wrist in the " + pose)
	if pose != "aimed grip":
		_check(body_errors.size() == 2 and body_errors.max() < 0.015, "Full-body wrists reach the " + pose)
	if check_fingers:
		_check(not index_offsets.is_empty() and index_offsets[0] > 0.055, "Right fingers face the frame in the " + pose)
		var wrist_bend := wrist_bends[0] if not wrist_bends.is_empty() else INF
		_check(wrist_bend < 45.0, "The firing wrist stays aligned with the forearm in the %s (%.0f°)" % [pose, wrist_bend])


func _reload_finger_clearance(view: Skeleton3D, part: MeshInstance3D) -> float:
	(part.get_parent() as BoneAttachment3D).on_skeleton_update()
	if part.global_basis.x.length() < 0.1:
		return INF # The authored clip hides the loader by scaling it down.
	var bounds := part.get_aabb()
	var center := bounds.get_center()
	var extent := bounds.size * 0.5
	var clearance := INF
	for joint: String in PistolHands.FINGER_JOINTS:
		var finger := view.find_bone("Left" + joint)
		var pose := view.get_bone_global_pose(finger)
		var links := view.get_bone_children(finger)
		var tip := view.get_bone_global_pose(links[0]).origin if not links.is_empty() else pose.origin + pose.basis.y * 0.009
		for sample: Vector3 in [pose.origin, pose.origin.lerp(tip, 0.5), tip]:
			var point := part.to_local(view.to_global(sample)) - center
			# Distance from the centerline sample to the capped cylinder envelope.
			var outside := Vector2(Vector2(point.x, point.y).length() - extent.x, absf(point.z) - extent.z)
			clearance = minf(clearance, outside.max(Vector2.ZERO).length() + minf(maxf(outside.x, outside.y), 0.0))
	return clearance


func _check_inventory(player: CharacterBody3D, weapon: RevolverWeapon) -> void:
	var saved := weapon.capture_travel_state()
	weapon.reload()
	player.server_select_quick_slot(0)
	await _frames(36)
	player.server_select_quick_slot(-2)
	await _frames(36)
	_check(player._pistol == weapon and weapon.revolver.action == &"Idle"
		and weapon.revolver.live_mask == saved.chamber_mask and weapon.revolver.chamber == saved.cylinder_index
		and weapon.revolver.spent_mask == saved.spent_chamber_mask,
		"Scrolling redraws the revolver and preserves the chamber load when holstering cancels reload")
	var inventory: Dictionary = player.capture_travel_inventory()
	change_scene_to_file(AUIREL)
	await scene_changed
	player = current_scene.get_node("TestPlayer") as CharacterBody3D
	player.restore_travel_inventory(inventory, current_scene)
	weapon = player._pistol as RevolverWeapon
	var stand := current_scene.get_node("RevolverStand") as PistolPickup
	_check(weapon != null and stand.taken and stand.weapon == weapon
		and weapon.revolver.live_mask == saved.chamber_mask and weapon.revolver.chamber == saved.cylinder_index
		and weapon.revolver.spent_mask == saved.spent_chamber_mask,
		"Travel to Auirel preserves the loaded chambers and uses the matching stand")
	var population := current_scene.get_node("Population")
	if not population.ready_to_live:
		await population.population_ready
	change_scene_to_file(TEST_ROOM)
	await scene_changed
	var room := current_scene as NetworkWorld
	room.play_offline()
	player = room.get_node("TestPlayer") as CharacterBody3D
	player.restore_travel_inventory(inventory, room)
	_check(room.restart_round(), "The room can restart with the revolver equipped")
	await _frames(4)
	stand = room.get_node(WALL_PICKUP) as PistolPickup
	_check(not stand.taken and player.revolver_ammo == 0 and player.weapon_inventory_mask == 0,
		"Restart clears the revolver slot and returns the pickup")


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		push_error("FAIL: " + label)
