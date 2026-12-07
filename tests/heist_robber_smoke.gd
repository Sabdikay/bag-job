extends SceneTree
## Run offline with --fixed-fps 60. Run the ENet pair with -- --avatar-host and -- --avatar-client.

const Settings := preload("res://scripts/game_settings.gd")
const ROOM := "res://scenes/greybox_test_room.tscn"
const AUIREL := "res://scenes/levels/auirel.tscn"
const PORT := 18426

var _failures := 0
var _settings: Settings


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_settings = root.get_node("GameSettings") as Settings
	var args := OS.get_cmdline_user_args()
	var host := "--avatar-host" in args
	var online := host or "--avatar-client" in args
	_settings.player_avatar = Settings.Avatar.HEIST_ROBBER if host else Settings.Avatar.COOL_GUY
	change_scene_to_file(ROOM)
	await scene_changed
	var room := current_scene as NetworkWorld
	if online:
		await _check_network(room, host)
	else:
		await _check_offline(room)
	if is_instance_valid(room):
		room.leave_session(false)
	if is_instance_valid(current_scene):
		current_scene.queue_free()
	await process_frame
	print("Heist Robber smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_offline(room: NetworkWorld) -> void:
	room.play_offline()
	var player := room.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	var menu := root.get_node("SettingsMenu")
	menu._refresh_ui()
	var options := menu.get_node("%PlayerAvatarOption") as OptionButton
	_check(options.get_item_index(Settings.Avatar.COOL_GUY) >= 0 and options.get_item_index(Settings.Avatar.HEIST_ROBBER) >= 0
		and options.get_selected_id() == Settings.Avatar.COOL_GUY, "Character menu offers both original players")
	var start := player.global_transform
	player.pocket_cash = 125
	await _check_look_down(player, "CH_Sweater", "CH_Jeans")
	_select_avatar(Settings.Avatar.HEIST_ROBBER)
	await _frames(3)
	var body := player.get_node_or_null("HeistRobber") as HeistRobberVisual
	_check(body != null and not player.has_node("CoolGuy"), "Changing character replaces the visual on the existing player")
	if body == null:
		return
	await _check_look_down(player, "CH_TrackTop", "CH_TrackPants")
	_check(player.global_transform == start and player.pocket_cash == 125
		and player._damage_hitboxes.get_skeleton() == player._skeleton,
		"Character change keeps player state and binds fitted hitboxes to the new skeleton")
	var animator: AnimationPlayer = player._character_animation_player
	for clip: StringName in [&"Idle", &"Walk", &"Run", &"CrouchIdle", &"CrouchWalk", &"ArmedIdle", &"ArmedWalk", &"Aim", &"Fire", &"ThrowGrenade"]:
		var animation: Animation = animator.get_animation(player._resolve_animation_name(clip))
		_check(animation != null and animation.get_track_count() > 10, "Imported authored " + String(clip))

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var mask_event := InputEventKey.new()
	mask_event.physical_keycode = KEY_M
	mask_event.pressed = true
	_check(InputMap.event_is_action(mask_event, &"toggle_balaclava"), "M is bound to the mask action")
	var captures_mouse := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_toggle_mask(player, mask_event, captures_mouse)
	await _frames(12)
	_check(player.robber_mask_on and body.balaclava.hand_weight() > 0.9 and body._mask_up.visible,
		"The hand reaches the folded mask before the fabric moves")
	await _frames(8)
	var partial_roll := body._mask_down.get_blend_shape_value(0)
	_check(body._mask_down.visible and partial_roll > 0.1 and partial_roll < 0.9,
		"The knitted mask visibly unrolls over the face")
	await _frames(22)
	_check(body._mask_down.visible and not body._mask_up.visible and body.balaclava.hand_weight() == 0.0
		and body._mask_down.layers == PlayerViewLayers.EXTERNAL_BODY, "Balaclava covers the face and stays out of the owner's camera")
	_toggle_mask(player, mask_event, captures_mouse)
	await _frames(42)
	_check(body._mask_up.visible and not body._mask_down.visible, "M rolls the balaclava up again")

	await _expect_clip(player, &"Idle_loop", &"Idle")
	await _expect_clip(player, &"Walk_loop", &"Walk")
	await _expect_clip(player, &"Run_loop", &"Run")
	player._set_crouching(true)
	await _expect_clip(player, &"Idle_loop", &"CrouchIdle")
	await _expect_clip(player, &"Walk_loop", &"CrouchWalk")
	player._set_crouching(false)
	var stand := room.get_node("Props/WeaponWall/PistolPickup") as PistolPickup
	stand.interact(player)
	await _expect_clip(player, &"Idle_loop", &"ArmedIdle")
	await _expect_clip(player, &"Walk_loop", &"ArmedWalk")
	_check(is_instance_valid(player._pistol_hands) and player._pistol_hands._body_sweater.name == &"CH_TrackTop",
		"First-person grips use the robber's gloves and tracksuit sleeves")
	_check_sleeve_material(player._pistol_hands)
	_toggle_mask(player, mask_event, captures_mouse)
	await _frames(20)
	var hands: PistolHands = player._pistol_hands
	var sidearm: PistolWeapon = player._pistol
	_check(player._left_hand_ik.influence > 0.9
		and hands._left_ik.target.origin.distance_to(sidearm.get_left_hand_target().origin) > 0.11
		and hands._right_ik.target.is_equal_approx(sidearm.get_right_hand_target()),
		"Both views use the left hand to pull the mask while retaining the firing grip")
	await _frames(22)
	_toggle_mask(player, mask_event, captures_mouse)
	await _frames(42)
	Input.action_press(&"aim")
	if not captures_mouse:
		# The headless display backend cannot capture the pointer. Sample the
		# same authored pose through the replicated aim flag.
		player._is_local_player = false
		player.robber_aiming = true
	await _expect_clip(player, &"Idle_loop", &"Aim")
	player._is_local_player = true
	player.robber_aiming = false
	player._handle_captured_fire_press()
	await _frames(18)
	_check(animator.current_animation == &"Fire" and player.robber_fire_serial == 1,
		"A live pistol shot plays the authored Fire clip")
	player._handle_fire_release()
	Input.action_release(&"aim")
	await _frames(50)
	var rifle_stand := room.get_node("Props/WeaponWall/AR15Pickup") as PistolPickup
	rifle_stand.interact(player)
	await _frames(5)
	await _check_rifle_wrist(player._pistol_hands)
	var skeleton: Skeleton3D = player._skeleton
	await skeleton.skeleton_updated
	var rifle_model := player._body_ar15.get_child(0) as Node3D
	var right_wrist := skeleton.get_bone_global_pose(skeleton.find_bone(&"RightHand"))
	var left_wrist := skeleton.get_bone_global_pose(skeleton.find_bone(&"LeftHand"))
	var fore_end := rifle_model.get_node("LeftHandGrip") as Marker3D
	_check(left_wrist.origin.distance_to((right_wrist * rifle_model.transform * fore_end.transform).origin) < 0.04,
		"The external rifle pose keeps the support hand on the fore-end")
	player.server_select_quick_slot(0)
	await _frames(30)

	player.grenade_stock = Vector3i(1, 0, 0)
	player.server_select_quick_slot(3)
	player.position = Vector3(0.0, 0.05, 7.5)
	player._handle_captured_fire_press()
	player._advance_grenade_throw(GrenadeModel.PIN_PULL_TIME)
	await _frames(2)
	_check(animator.current_animation == &"ThrowGrenade" and player._held_grenade != null
		and not player._held_grenade.pin.visible, "Priming uses the authored throw pose and the gameplay pin")
	player.server_throw(true)
	player._advance_grenade_throw(player.GRENADE_WINDUP + 0.01)
	await _frames(2)
	_check(animator.current_animation == &"ThrowGrenade" and player.grenade_stock == Vector3i.ZERO
		and room.has_node("Props/Grenade_1"), "Throwing samples the follow-through and releases a gameplay grenade")
	player._advance_grenade_throw(player.GRENADE_FOLLOW_THROUGH)
	await _frames(2)

	var inventory: Dictionary = player.capture_travel_inventory()
	_select_avatar(Settings.Avatar.COOL_GUY)
	await _frames(3)
	_check(player.has_node("CoolGuy") and player._damage_hitboxes.get_skeleton() == player._skeleton
		and player._smoking_visual._skeleton == player._skeleton
		and inventory.weapons.size() == 2 and player.owns_weapon(PistolWeapon.Kind.PISTOL) and player.owns_weapon(PistolWeapon.Kind.AR15),
		"Switching back rebinds appearance and keeps both owned weapons")
	_select_avatar(Settings.Avatar.HEIST_ROBBER)
	await _frames(3)
	player.server_toggle_robber_mask()
	menu.travel_between_levels()
	while menu._loading:
		await process_frame
	var arriving := current_scene.get_node("TestPlayer") as CharacterBody3D
	_check(current_scene.scene_file_path == AUIREL and arriving.has_node("HeistRobber")
		and arriving.robber_mask_on and arriving.owns_weapon(PistolWeapon.Kind.PISTOL),
		"Travel to Auirel keeps the selected body, mask, and loadout")
	menu.travel_between_levels()
	while menu._loading:
		await process_frame
	var returned := current_scene.get_node("TestPlayer") as CharacterBody3D
	_check(current_scene.scene_file_path == ROOM and returned.has_node("HeistRobber") and returned.robber_mask_on,
		"Returning to Test Room restores the masked robber")
	_check((current_scene as NetworkWorld).restart_round(), "The room restarts with Heist Robber equipped")
	await _frames(3)
	_check(returned.has_node("HeistRobber") and not returned.robber_mask_on, "Restart keeps the avatar and rolls up the mask")


func _check_sleeve_material(hands: PistolHands) -> void:
	var sleeves: Mesh = hands._sleeves.mesh
	var jacket: Mesh = hands._body_sweater.mesh
	var cloth := jacket.surface_get_material(jacket.get_surface_count() - 2) as ShaderMaterial
	var first_person_cloth := hands._sleeves.get_active_material(0) as ShaderMaterial
	var arrays := sleeves.surface_get_arrays(0)
	_check(sleeves.get_surface_count() == 2 and arrays[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array
		and arrays[Mesh.ARRAY_CUSTOM0].size() == arrays[Mesh.ARRAY_VERTEX].size() * 3
		and cloth != null and first_person_cloth != null and first_person_cloth != cloth,
		"The closed sleeve carries stripes in its cloth and has a private first-person material")
	if first_person_cloth != null and cloth != null:
		hands._view_materials.set_pullback(1.0)
		_check(is_equal_approx(float(first_person_cloth.get_shader_parameter(&"z_clip_scale")), 0.01)
			and is_equal_approx(float(cloth.get_shader_parameter(&"z_clip_scale")), 1.0),
			"Near-wall depth correction keeps the striped sleeve with the hands")
		hands._view_materials.set_pullback(0.0)


func _check_rifle_wrist(hands: PistolHands) -> void:
	var rig := hands._skeleton
	await rig.skeleton_updated
	var wrist_index := rig.find_bone(&"RightHand")
	var wrist := rig.get_bone_global_pose(wrist_index)
	var elbow := rig.get_bone_global_pose(rig.find_bone(&"RightLowerArm"))
	var forearm_axis := wrist.basis * rig.get_bone_rest(wrist_index).basis.inverse() * Vector3.UP
	var wrist_angle := rad_to_deg(forearm_axis.angle_to(wrist.origin - elbow.origin))
	_check(wrist_angle < 75.0 and rig.to_global(wrist.origin).distance_to(hands._right_ik.target.origin) < 0.015,
		"The firing glove reaches the rifle grip without folding back over the forearm (%.0f°)" % wrist_angle)


func _check_network(room: NetworkWorld, host: bool) -> void:
	var error := room.host_enet(PORT) if host else room.join_enet("127.0.0.1", PORT)
	_check(error == OK, "Starts local ENet session")
	if error != OK:
		return
	var host_player := room.get_node("TestPlayer") as CharacterBody3D
	var guest: CharacterBody3D
	for frame: int in 480:
		await create_timer(0.016).timeout
		for peer: int in room._peer_players:
			if peer != 1:
				guest = room._peer_players[peer] as CharacterBody3D
		if is_instance_valid(guest):
			break
	_check(guest != null, "Guest registers")
	if guest == null:
		return
	if host:
		room.request_robber_mask()
	for frame: int in 480:
		if host_player.robber_mask_on and host_player.has_node("HeistRobber"):
			break
		await create_timer(0.016).timeout
	_check(host_player.robber_mask_on and host_player.has_node("HeistRobber") and guest.has_node("CoolGuy"),
		"Host's spawn choice and mask reach the guest without changing the guest's own choice")
	if not host:
		_select_avatar(Settings.Avatar.HEIST_ROBBER)
		for frame: int in 480:
			if guest.has_node("HeistRobber"):
				break
			await create_timer(0.016).timeout
		room.request_robber_mask()
	for frame: int in 480:
		if guest.has_node("HeistRobber") and guest.robber_mask_on and guest._balaclava._down.visible:
			break
		await create_timer(0.016).timeout
	_check(guest.has_node("HeistRobber") and guest.robber_mask_on, "Guest changes character and mask through the host")
	var names := {Settings.Avatar.COOL_GUY: "CoolGuy", Settings.Avatar.DEX: "Dex", Settings.Avatar.COLE: "Cole"}
	for avatar: int in names:
		var model_name: String = names[avatar]
		if not host:
			# Leave each replicated state visible across multiple host frames.
			await create_timer(0.7).timeout
			_select_avatar(avatar)
		for frame: int in 480:
			if not is_instance_valid(guest):
				_check(false, "Guest disconnected during the avatar check")
				return
			if guest.has_node(model_name) and guest.avatar_kind == avatar:
				break
			await create_timer(0.016).timeout
		_check(guest.has_node(model_name) and guest.avatar_kind == avatar
			and guest._damage_hitboxes.get_skeleton() == guest._skeleton,
			model_name + " selection and the replacement rig reach both peers")
		if not host:
			room.request_robber_mask()
		for frame: int in 120:
			if guest.robber_mask_on and guest._balaclava._down.visible:
				break
			await create_timer(0.016).timeout
		_check(guest.robber_mask_on and guest._balaclava._down.visible, model_name + " puts on the mask on both peers")
		if not host:
			await create_timer(0.7).timeout
			room.request_robber_mask()
		for frame: int in 120:
			if not guest.robber_mask_on and not guest._balaclava._down.visible:
				break
			await create_timer(0.016).timeout
		_check(not guest.robber_mask_on and not guest._balaclava._down.visible, model_name + " takes off the mask on both peers")
	if host:
		var gun := preload("res://scenes/objects/revolver_weapon.tscn").instantiate() as RevolverWeapon
		host_player.equip_pistol(gun, true)
		await create_timer(0.8).timeout
		gun.revolver.restore_load(CartoonRevolver.FULL_CYLINDER ^ 1, 0, 1)
		gun.reload()
	var props := room.get_node("Props")
	for frame: int in 240:
		if props.has_node("RevolverSpentCase"):
			break
		await create_timer(0.016).timeout
	_check(props.has_node("RevolverSpentCase")
		and props.find_children("RevolverCartridge*", "RigidBody3D", false, false).size() == 5,
		"Both peers see five intact cartridges and one fired case from the partial reload")
	await create_timer(0.7).timeout


func _select_avatar(avatar: int) -> void:
	# Exercise the same listener as the menu without saving over the user's profile.
	_settings.player_avatar = avatar
	_settings.player_avatar_changed.emit(avatar)
	_settings.settings_changed.emit()


func _toggle_mask(player: CharacterBody3D, event: InputEventKey, captures_mouse: bool) -> void:
	if captures_mouse:
		player._unhandled_input(event)
	else:
		player._request_robber_mask()


func _expect_clip(player: CharacterBody3D, locomotion: StringName, expected: StringName) -> void:
	player.locomotion_animation = locomotion
	await _frames(2)
	var animator: AnimationPlayer = player._character_animation_player
	_check(animator.current_animation == player._resolve_animation_name(expected), "Gameplay selects " + String(expected))


func _check_look_down(player: CharacterBody3D, top_name: String, pants_name: String) -> void:
	var body := player._body_model as Node3D
	var top := body.find_child(top_name, true, false) as MeshInstance3D
	var pants := body.find_child(pants_name, true, false) as MeshInstance3D
	if top == null or pants == null:
		_check(false, "%s has separate upper and lower body meshes" % body.name)
		return
	var starting_pitch: float = player._look_pitch
	var torso := player._first_person_torso as MeshInstance3D
	for crouched: bool in [false, true]:
		player._set_crouching(crouched)
		await _frames(16)
		if crouched and player._robber != null:
			for pitch_deg: float in [0.0, -25.0]:
				player._look_pitch = deg_to_rad(pitch_deg)
				player._apply_camera_pose(player._look_pitch)
				player._update_first_person_body_view()
				_check((top.layers & player.camera.cull_mask) == 0
					and (pants.layers & player.camera.cull_mask) != 0
					and (top.layers & PlayerViewLayers.EXTERNAL_BODY) != 0
					and torso != null and torso.visible,
					"%s crouched camera hides upper body at %.0f deg" % [body.name, pitch_deg])
		player._look_pitch = deg_to_rad(-83.0 if not crouched else -56.0)
		player._apply_camera_pose(player._look_pitch)
		var view: Transform3D = player.camera.transform
		player._update_first_person_body_view()
		var top_visible: bool = top.layers & player.camera.cull_mask != 0
		_check(top_visible != crouched and pants.layers & player.camera.cull_mask != 0
			and top.layers & PlayerViewLayers.EXTERNAL_BODY != 0 and player.camera.transform == view
			and torso != null and torso.visible == crouched and torso.layers == PlayerViewLayers.FIRST_PERSON
			and torso.mesh.get_surface_count() > 0 and torso.mesh.surface_get_material(0) == top.get_active_material(0),
			"%s look-down view preserves the legs and camera transform (crouched %s)" % [body.name, crouched])
	player._set_crouching(false)
	player._look_pitch = starting_pitch
	player._apply_camera_pose(starting_pitch)
	if player._robber != null:
		await _frames(2)
		player._update_first_person_body_view()
		_check(player._crouch_weight > 0.0 and (top.layers & player.camera.cull_mask) == 0,
			"%s keeps upper body hidden while rising out of crouch" % body.name)
	await _frames(16)
	_check(top.layers & player.camera.cull_mask != 0 and torso != null and not torso.visible,
		"%s upper body returns when the player looks up" % body.name)


func _frames(count: int) -> void:
	for frame: int in count:
		await process_frame


func _check(passed: bool, message: String) -> void:
	print(("PASS: " if passed else "FAIL: ") + message)
	if not passed:
		_failures += 1
