extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/smoking_smoke.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var tilted := Basis(Vector3.RIGHT, 0.31).scaled(Vector3(1.0004, 0.998, 1.005))
	tilted.z += tilted.x * 0.003
	for step: int in 11:
		var mixed := SmokingVisual._blend_prop_pose(Transform3D.IDENTITY, Transform3D(tilted, Vector3.UP), step / 10.0)
		assert(mixed.basis.is_finite() and is_equal_approx(mixed.basis.determinant(), 1.0),
			"Animated scale and shear are removed before smoking rotations are interpolated")
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(world)
	current_scene = world
	await process_frame
	world.play_offline()
	var officer := world.get_node("Officer")
	assert(officer.has_node("Smoking"), "First-room officer wears the cigar")
	var officer_prop: SmokingProp = officer.get_node("Smoking")._prop
	assert(officer_prop != null and officer_prop.kind == 1, "Officer cigar binds to his head")
	var npc_smoking: Node = officer.get_node("Smoking")
	assert(npc_smoking.mouth_position.z < 0.13, "Cigar mouth end penetrates the face surface instead of hovering outside")
	var contact: Transform3D = preload("res://scripts/presentation/smoking_grip.gd").wrist_pose(
		npc_smoking._smoking_pose(0.0), true
	)
	var skeleton: Skeleton3D = npc_smoking._skeleton
	var walk_wrist := skeleton.global_transform * skeleton.get_bone_global_pose(npc_smoking._wrist_bone)
	var free_start: Transform3D = npc_smoking._free_hand_pose(contact, 0.0)
	var free_middle: Transform3D = npc_smoking._free_hand_pose(contact, 0.5)
	var free_end: Transform3D = npc_smoking._free_hand_pose(contact, 1.0)
	assert(free_start.is_equal_approx(walk_wrist) and free_end.is_equal_approx(contact),
		"Empty-hand motion joins the current walk pose and the cigar grip without a jump")
	assert(free_middle.origin.distance_to(walk_wrist.origin.lerp(contact.origin, 0.5)) < 0.12,
		"Empty wrist stays near its direct path instead of swinging out in front")
	var previous_lower_y: float = officer.to_local(npc_smoking._smoking_pose(0.0).origin).y
	var previous_raise_y: float = officer.to_local(npc_smoking._smoking_pose(0.0, true).origin).y
	for travel_weight: float in [0.1, 0.25, 0.5, 0.75, 0.9, 1.0]:
		var lowering_point: Vector3 = officer.to_local(npc_smoking._smoking_pose(travel_weight).origin)
		var raising_point: Vector3 = officer.to_local(npc_smoking._smoking_pose(travel_weight, true).origin)
		if travel_weight >= 0.25:
			for travel_point: Vector3 in [lowering_point, raising_point]:
				assert(travel_point.x < -0.10 and travel_point.z > 0.11,
					"Officer moves his smoking hand around the right-front of his chest instead of through it")
		assert(lowering_point.y <= previous_lower_y and raising_point.y <= previous_raise_y,
			"Officer's smoking hand travels monotonically without a vertical loop or eye-level overshoot")
		previous_lower_y = lowering_point.y
		previous_raise_y = raising_point.y
	assert(npc_smoking._smoking_pose(0.5).origin.distance_to(npc_smoking._smoking_pose(0.5, true).origin) > 0.015,
		"Officer uses distinct lowering and raising arcs instead of reversing one mechanical path")
	var elbow_positions: Array[Vector3] = []
	var elbow_bone := skeleton.find_bone("RightLowerArm")
	var observe_elbow := func():
		if npc_smoking._clock >= 3.95 and npc_smoking._clock <= 4.2:
			elbow_positions.append(officer.to_local(skeleton.to_global(skeleton.get_bone_global_pose(elbow_bone).origin)))
	skeleton.skeleton_updated.connect(observe_elbow)
	for frame: int in 360:
		await physics_frame
	skeleton.skeleton_updated.disconnect(observe_elbow)
	assert(not elbow_positions.is_empty())
	for elbow in elbow_positions:
		assert(elbow.y < 1.12 and elbow.z > 0.12, "Elbow stays low and in front at mouth contact")
	assert(npc_smoking._lower_weight > 0.95 and npc_smoking._ik.interpolation > 0.95, "Officer holds the cigar away from his mouth with the arm engaged")
	assert(npc_smoking._ik.override_tip_basis and npc_smoking._grip.grip > 0.95, "NPC uses an oriented wrist and finger pinch while holding the cigar")
	for frame: int in 300:
		await physics_frame
	assert(npc_smoking._lower_weight < 0.01 and npc_smoking._ik.interpolation < 0.01, "Officer returns the cigar and releases his hand")
	assert(officer_prop.smoke.emitting, "Living smoking NPC continues emitting smoke through the cycle")
	assert(officer_prop.smoke.mesh is QuadMesh, "Smoke uses soft textured wisps rather than solid spheres")
	assert(officer_prop.smoke.color_ramp.sample(0.2).r < 0.5, "Cigar smoke is darker gray")
	var settings: Node = root.get_node("GameSettings")
	var original_selection: int = settings.taunt_hands
	var menu := root.get_node("SettingsMenu")
	assert(menu._hands_option.get_item_index(3) >= 0 and menu._hands_option.get_item_index(4) >= 0, "Both smoking choices appear in settings")
	var player := world.get_node("TestPlayer") as CharacterBody3D
	var visual: SmokingVisual = player._smoking_visual
	assert(visual != null)
	var f := InputEventKey.new()
	f.physical_keycode = settings.taunt_key as Key
	f.keycode = settings.taunt_key as Key
	f.pressed = true
	settings.taunt_hands = 3
	player._unhandled_input(f)
	assert(player._smoke_state == SmokingVisual.MOUTH and visual._mouth.visible, "First F puts the joint in the mouth")
	for geometry: GeometryInstance3D in visual._mouth.find_children("*", "GeometryInstance3D", true, false):
		assert((geometry.layers & player.camera.cull_mask) == 0, "Owner camera cannot see the duplicate body prop or its smoke")
	assert(visual._mouth.smoke.emitting and visual._view.visible, "Joint smoke and first-person mouth prop appear")
	assert(visual._view.smoke.emitting, "Local character has camera-visible smoke")
	assert(visual._mouth.smoke.color_ramp.sample(0.2).r > 0.85, "Joint smoke is pale white")
	player._last_smoke_tap_ms = -1000
	player._unhandled_input(f)
	assert(player._smoke_state == SmokingVisual.HAND and visual._hand.visible, "Next F removes the joint to the hand")
	assert(visual._hand.smoke.emitting and visual._view.smoke.emitting, "Held prop emits smoke externally and in first person")
	var original_pitch: float = player.camera.rotation.x
	player._look_pitch = -0.9
	player.camera.rotation.x = -0.9
	for frame: int in 35:
		await process_frame
	assert(not visual._view.visible and visual._hand.visible, "Looking down shows the real hand prop without the camera duplicate")
	assert(visual._hand_ik.interpolation > 0.95 and visual._grip.grip > 0.95, "Held prop has an arm pose and finger pinch")
	var held_position: Vector3 = visual._hand.global_position
	player._look_pitch = original_pitch
	player.camera.rotation.x = original_pitch
	await process_frame
	assert(visual._view.visible, "Forward view retains the existing hand presentation")
	assert(held_position.distance_to(visual._hand.global_position) < 0.05, "Tilting the camera does not move the body-held prop")
	player._unhandled_input(f)
	player._unhandled_input(f)
	assert(player._smoke_state == SmokingVisual.PINNED and visual._mouth.visible, "Double F leaves the joint in the mouth")
	var stand := world.get_node("Props/PistolStand") as PistolPickup
	player.equip_pistol(stand.weapon)
	var gun: PistolWeapon = player._pistol
	gun.shot_audio.stream = null
	var ammo: int = gun.pistol.ammo
	gun.pull_trigger()
	for frame: int in 30:
		await process_frame
	gun.release_trigger()
	assert(gun.pistol.ammo == ammo - 1 and visual._mouth.visible, "Player fires while the joint remains in the mouth")
	player._last_smoke_tap_ms = -1000
	player._unhandled_input(f)
	await _check_sidearm_handoff(player, visual, gun)
	settings.taunt_hands = 4
	player._unhandled_input(f)
	assert(player._smoke_kind == 4 and visual._mouth.visible and visual._mouth.kind == 1, "F selects the cigar asset")
	for frame: int in 35:
		await process_frame
	assert(visual._view.transform.basis.y.z < -0.9, "Ember points away from the camera, not into the mouth")
	assert(visual._view.position.distance_to(SmokingVisual.VIEW_MOUTH) < 0.001, "Mouth transition settles at the lips")
	var ember := visual._view.get_node("Ember") as MeshInstance3D
	assert(ember.position.y > 0.08 and ember.position.y < 0.105, "Burning cigar shortens while staying separated from the mouth origin")
	assert((visual._view.transform * ember.position).z < visual._view.position.z, "Ember is farther from the eye than the mouth end")
	player._last_smoke_tap_ms = -1000
	player._unhandled_input(f)
	assert(player._smoke_state == SmokingVisual.HAND, "Pistol allows taking the cigar out")
	await _check_sidearm_handoff(player, visual, gun)
	var revolver_pickup := world.get_node("Props/RevolverStand") as PistolPickup
	player.unequip_pistol(gun)
	player.equip_pistol(revolver_pickup.weapon)
	gun = player._pistol
	await _check_sidearm_handoff(player, visual, gun)
	var rifle_pickup := world.get_node("Props/MiddleDisplay/AR15Pickup") as PistolPickup
	player.unequip_pistol(gun)
	player.equip_pistol(rifle_pickup.weapon)
	player._update_pistol_presentation(0.016)
	assert(player._smoke_state == SmokingVisual.MOUTH, "Drawing a rifle returns a held cigar to the mouth")
	assert(player._smoking_session.state == SmokingVisual.MOUTH, "Rifle return keeps authoritative puff timing at the mouth")
	player._last_smoke_tap_ms = -1000
	player._unhandled_input(f)
	assert(player._smoke_state != SmokingVisual.HAND, "Rifle keeps both hands free of the cigar")
	player.restart_for_round(player.global_transform)
	assert(player._smoke_state == SmokingVisual.OFF and not visual._mouth.visible, "Restart clears the smoking prop")
	settings.taunt_hands = original_selection
	print("Smoking smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_sidearm_handoff(player: CharacterBody3D, visual: SmokingVisual, weapon: PistolWeapon) -> void:
	var faces_outward := true
	for frame: int in 40:
		await process_frame
		faces_outward = faces_outward and visual._view.basis.y.z < -0.15 \
			and visual._hand.global_basis.y.dot(-player.global_basis.z) > 0.15
	_check(faces_outward, "The ember points away from the player throughout the handoff in both views")
	var hands: PistolHands = player._pistol_hands
	_check(hands._left_ik.target.origin.distance_to(weapon.get_left_hand_target().origin) > 0.10
		and hands._right_ik.target.is_equal_approx(weapon.get_right_hand_target()),
		"Sidearm keeps its firing hand while the first-person support hand follows the smoking prop")
	var skeleton := hands._skeleton
	var index := skeleton.find_bone(&"LeftIndexIntermediate")
	var middle := skeleton.find_bone(&"LeftMiddleIntermediate")
	var gaps: Array[float] = []
	var measure := func() -> void:
		var pinch := skeleton.get_bone_global_pose(index).origin.lerp(skeleton.get_bone_global_pose(middle).origin, 0.5)
		var contact := visual._view.to_local(skeleton.to_global(pinch))
		var stem := Vector3.UP * clampf(contact.y, 0.0, visual._view._length)
		gaps.append(contact.distance_to(stem))
	skeleton.skeleton_updated.connect(measure)
	for frame: int in 3:
		await process_frame
	skeleton.skeleton_updated.disconnect(measure)
	_check(not gaps.is_empty() and gaps.max() < 0.009, "The visible sidearm hand pinches the stem")
	var pitch: float = player._look_pitch
	player._look_pitch = -0.9
	await process_frame
	await process_frame
	_check(visual._view.visible, "Looking down keeps the prop on the first-person smoking hand")
	for part: GeometryInstance3D in visual._hand.find_children("*", "GeometryInstance3D", true, false):
		_check((part.layers & player.camera.cull_mask) == 0, "The body prop stays hidden from the owner's camera")
	player._look_pitch = pitch


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
