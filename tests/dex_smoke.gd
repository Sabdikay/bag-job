extends SceneTree
## Authored player smoke for Dex and Cole. Run headless with --fixed-fps 60.

const Settings := preload("res://scripts/game_settings.gd")
const PLAYER := preload("res://scenes/player/test_player.tscn")
const COLE_CLIPS: Array[StringName] = [
	&"Aim", &"AimWalk", &"ArmedIdle", &"ArmedRun", &"ArmedWalk", &"CarEnter", &"CarExit", &"Carjack",
	&"CrouchIdle", &"CrouchWalk", &"Dead", &"Death", &"Draw", &"Drive", &"DriveAim", &"DriveCruise",
	&"Fall", &"Fire", &"GloveTug", &"HandsUp", &"HitReact", &"Holster", &"Idle", &"Jog", &"JumpStart",
	&"Land", &"LeanCar", &"OpenDoor", &"Phone", &"PickUp", &"Punch", &"Reload", &"Reverse", &"Search",
	&"Sprint", &"StrafeLeft", &"StrafeRight", &"Talk", &"ThrowGrenade", &"TurnLeft", &"TurnRight", &"Walk", &"WalkBack",
]
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings := root.get_node(^"GameSettings") as Settings
	var previous_avatar := settings.player_avatar
	for avatar: int in [Settings.Avatar.DEX, Settings.Avatar.COLE]:
		settings.player_avatar = avatar
		await _check_avatar(avatar)
	settings.player_avatar = previous_avatar
	print("Authored player smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_avatar(avatar: int) -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(80.0, 0.2, 80.0)
	floor_collision.shape = floor_shape
	var floor_body := StaticBody3D.new()
	floor_body.position.y = -0.10
	floor_body.add_child(floor_collision)
	world.add_child(floor_body)
	var player := PLAYER.instantiate() as CharacterBody3D
	world.add_child(player)
	await _frames(5)
	var choice := root.get_node(^"SettingsMenu").get_node(^"%PlayerAvatarOption") as OptionButton
	var visual := player._body_model as AnimatedPlayerVisual
	_check(choice.get_item_index(avatar) >= 0 and visual != null and player.avatar_kind == avatar,
		"The character menu offers the authored avatar and a saved choice spawns him")
	if visual == null:
		world.queue_free()
		await process_frame
		return
	var clip_count := 43 if avatar == Settings.Avatar.COLE else 39
	_check(visual.animator.get_animation_list().size() == clip_count and player._damage_hitboxes.get_skeleton() == player._skeleton,
		"%s has all %d imported clips and fitted hitboxes" % [visual.name, clip_count])
	if avatar == Settings.Avatar.COLE:
		_check_cole_clips(player, visual)
	player._is_local_player = false # Drive existing host input directly under the headless display backend.
	await _check_locomotion(player, visual)
	player._is_local_player = true
	player.set_physics_process(false)
	await _check_weapon(player, visual, PistolWeapon.Kind.AR15)
	await _check_weapon(player, visual, PistolWeapon.Kind.REVOLVER)
	player.server_select_quick_slot(0)
	await _frames(35)
	player.grenade_stock = Vector3i(1, 0, 0)
	player.server_select_quick_slot(3)
	player._handle_captured_fire_press()
	player._advance_grenade_throw(GrenadeModel.PIN_PULL_TIME)
	await _frames(2)
	_check(visual.animator.current_animation == &"ThrowGrenade" and player._held_grenade != null
		and not player._held_grenade.pin.visible, "The avatar primes the shared grenade with his authored throw")
	player.server_throw(true)
	player._advance_grenade_throw(player.GRENADE_WINDUP + 0.01)
	await _frames(2)
	_check(player.grenade_stock == Vector3i.ZERO, "The avatar releases the gameplay grenade")
	player._advance_grenade_throw(player.GRENADE_FOLLOW_THROUGH)
	player.apply_weapon_damage(1.0, "body")
	await _frames(3)
	_check(visual.animator.current_animation == &"HitReact", "Damage plays the avatar's hit reaction")
	player.apply_weapon_damage(1000.0, "body")
	await _frames(96)
	_check(player._is_dead and visual.animator.current_animation == &"Dead", "The avatar's death settles into the authored final pose")
	player.restart_for_round(Transform3D.IDENTITY)
	await _frames(3)
	_check(player._body_model == visual and not player._is_dead and visual.animator.current_animation == &"Idle", "Restart revives the avatar without changing selection")
	world.queue_free()
	await process_frame


func _check_cole_clips(player: CharacterBody3D, visual: AnimatedPlayerVisual) -> void:
	var skeleton: Skeleton3D = player._skeleton
	for clip: StringName in COLE_CLIPS:
		var animation := visual.animator.get_animation(clip) if visual.animator.has_animation(clip) else null
		if animation == null:
			_check(false, "Cole is missing " + String(clip))
			continue
		visual.animator.play(clip)
		for fraction: float in [0.0, 0.5, 0.95]:
			visual.animator.seek(animation.length * fraction, true)
			var pose_is_finite := true
			for bone: int in skeleton.get_bone_count():
				pose_is_finite = pose_is_finite and skeleton.get_bone_global_pose(bone).is_finite()
			_check(pose_is_finite, "Cole samples %s at %s" % [clip, fraction])
	visual.animator.stop()


func _check_locomotion(player: CharacterBody3D, visual: AnimatedPlayerVisual) -> void:
	player.set_server_input(Vector2(0, -1), false, false, 0.0, 0.0)
	await _frames(19)
	_check(visual.animator.current_animation == &"Jog", "Forward movement plays the avatar's jog")
	player.set_server_input(Vector2(0, -1), true, false, 0.0, 0.0)
	await _frames(16)
	_check(visual.animator.current_animation == &"Sprint", "Sprinting uses the avatar's sprint cycle")
	player.set_server_input(Vector2(-1, 0), false, false, 0.0, 0.0)
	await _frames(28)
	_check(visual.animator.current_animation == &"StrafeLeft", "Sidestep uses the directional clip")
	player.set_server_input(Vector2.ZERO, false, false, 0.0, 0.0, Vector2.ZERO, true)
	await _frames(17)
	_check(visual.animator.current_animation == &"CrouchIdle", "Crouching samples the avatar's own stance")
	player.set_server_input(Vector2.ZERO, false, false, 0.0, 0.0)
	await _frames(15)
	player.set_server_input(Vector2.ZERO, false, true, 0.0, 0.0)
	var clips: Dictionary[StringName, bool] = {}
	for frame: int in 68:
		await process_frame
		clips[visual.animator.current_animation] = true
	player.set_server_input(Vector2.ZERO, false, false, 0.0, 0.0)
	_check(clips.has(&"JumpStart") and clips.has(&"Fall") and clips.has(&"Land") and player.is_on_floor(),
		"Jump, airborne and landing clips follow the real floor state")
	await _frames(20)
	_check(visual.animator.current_animation == &"Idle", "The avatar returns to idle after landing")


func _check_weapon(player: CharacterBody3D, visual: AnimatedPlayerVisual, kind: PistolWeapon.Kind) -> void:
	var weapon: PistolWeapon = player.WEAPON_VIEWS[kind].instantiate()
	player.equip_pistol(weapon, true)
	await _frames(3)
	_check(visual.animator.current_animation == &"Draw", "The avatar animates drawing " + weapon.display_name)
	await _frames(42)
	var hands: PistolHands = player._pistol_hands
	var torso: Mesh = player._first_person_torso.mesh
	var overlay_material := visual.torso_overlay.get_active_material(0).resource_name
	var has_overlay := false
	for surface: int in torso.get_surface_count():
		has_overlay = has_overlay or torso.surface_get_material(surface).resource_name == overlay_material
	_check(hands._body_sweater == visual.garment and has_overlay,
		"%s keeps his own sleeves and layered clothing in first person" % visual.name)
	if visual is ColeVisual:
		var watch_mesh := hands._skeleton.get_node_or_null(^"CH_Watch") as MeshInstance3D
		_check(watch_mesh != null and watch_mesh.layers == PlayerViewLayers.FIRST_PERSON
			and visual.wrist_accessory.layers == PlayerViewLayers.EXTERNAL_BODY,
			"Cole's watch is skinned to the first-person wrist and visible once")
	var full := weapon.capture_travel_state().ammo
	player._handle_captured_fire_press()
	await _frames(30)
	player._handle_fire_release()
	_check(weapon.capture_travel_state().ammo == full - 1, "The avatar fires " + weapon.display_name)
	player.server_reload_weapon()
	await _frames(10)
	_check(visual.animator.current_animation == &"Reload", "The avatar plays the authored reload with " + weapon.display_name)
	if weapon is RevolverWeapon:
		await _frames(32)
		var reflected := player._body_revolver.get_child(0) as CartoonRevolver
		_check(weapon.revolver.ammo == full - 1 and reflected.ammo == full - 1
			and reflected._live_meshes.filter(func(cartridge: MeshInstance3D) -> bool: return cartridge.visible).size() == full - 1,
			"%s keeps the unfired rounds visible on the body during extraction" % visual.name)
		await _frames(55)
		_check(weapon.revolver.ammo == full and reflected.ammo == full and not reflected._fresh_rounds.visible,
			"%s seats the replacement rounds in both views" % visual.name)
		await _frames(63)
	else:
		await _frames(150)
	_check(weapon.capture_travel_state().ammo == full and hands.visible, "The shared reload refills " + weapon.display_name)


func _frames(count: int) -> void:
	for frame: int in count:
		await process_frame


func _check(passed: bool, message: String) -> void:
	if passed:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error(message)
