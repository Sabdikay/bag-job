extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/smoking_smoke.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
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
	for frame: int in 360:
		await physics_frame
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
	var stand := world.get_node("Props/WeaponWall/PistolPickup") as PistolPickup
	player.equip_pistol(stand.weapon)
	var gun: PistolWeapon = player._pistol
	gun.shot_audio.stream = null
	var ammo: int = gun.pistol.ammo
	gun.pull_trigger()
	for frame: int in 30:
		await process_frame
	gun.release_trigger()
	assert(gun.pistol.ammo == ammo - 1 and visual._mouth.visible, "Player fires while the joint remains in the mouth")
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
	var rifle_pickup := world.get_node("Props/WeaponWall/AR15Pickup") as PistolPickup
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
	print("Smoking smoke: PASS")
	quit(0)
