extends SceneTree
## Godot --headless --fixed-fps 60 --path . --script res://tests/dex_smoke.gd

const Settings := preload("res://scripts/game_settings.gd")
const PLAYER := preload("res://scenes/player/test_player.tscn")
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings := root.get_node(^"GameSettings") as Settings
	var previous_avatar := settings.player_avatar
	settings.player_avatar = Settings.Avatar.DEX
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
	var dex := player._body_model as DexVisual
	_check(choice.get_item_index(Settings.Avatar.DEX) >= 0 and dex != null,
		"The character menu offers Dex and a saved choice spawns him")
	if dex == null:
		settings.player_avatar = previous_avatar
		quit(1)
		return
	_check(dex.animator.get_animation_list().size() == 39 and player._damage_hitboxes.get_skeleton() == player._skeleton,
		"All 39 imported clips and the fitted player hitboxes are present")
	player._is_local_player = false # Drive existing host input directly under the headless display backend.
	await _check_locomotion(player, dex)
	player._is_local_player = true
	player.set_physics_process(false)
	await _check_weapon(player, dex, PistolWeapon.Kind.AR15)
	await _check_weapon(player, dex, PistolWeapon.Kind.REVOLVER)
	player.server_select_quick_slot(0)
	await _frames(35)
	player.grenade_stock = Vector3i(1, 0, 0)
	player.server_select_quick_slot(3)
	player._handle_captured_fire_press()
	player._advance_grenade_throw(GrenadeModel.PIN_PULL_TIME)
	await _frames(2)
	_check(dex.animator.current_animation == &"ThrowGrenade" and player._held_grenade != null
		and not player._held_grenade.pin.visible, "Dex primes the shared grenade with his authored throw")
	player.server_throw(true)
	player._advance_grenade_throw(player.GRENADE_WINDUP + 0.01)
	await _frames(2)
	_check(player.grenade_stock == Vector3i.ZERO, "Dex releases the gameplay grenade")
	player._advance_grenade_throw(player.GRENADE_FOLLOW_THROUGH)
	player.apply_weapon_damage(1.0, "body")
	await _frames(3)
	_check(dex.animator.current_animation == &"HitReact", "Damage plays Dex's hit reaction")
	player.apply_weapon_damage(1000.0, "body")
	await _frames(96)
	_check(player._is_dead and dex.animator.current_animation == &"Dead", "Dex's death settles into the authored final pose")
	player.restart_for_round(Transform3D.IDENTITY)
	await _frames(3)
	_check(player._body_model == dex and not player._is_dead and dex.animator.current_animation == &"Idle", "Restart revives Dex without changing selection")
	settings.player_avatar = previous_avatar
	world.queue_free()
	await process_frame
	print("Dex smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_locomotion(player: CharacterBody3D, dex: DexVisual) -> void:
	player.set_server_input(Vector2(0, -1), false, false, 0.0, 0.0)
	await _frames(19)
	_check(dex.animator.current_animation == &"Jog", "Forward movement plays Dex's jog")
	player.set_server_input(Vector2(0, -1), true, false, 0.0, 0.0)
	await _frames(16)
	_check(dex.animator.current_animation == &"Sprint", "Sprinting uses Dex's sprint cycle")
	player.set_server_input(Vector2(-1, 0), false, false, 0.0, 0.0)
	await _frames(28)
	_check(dex.animator.current_animation == &"StrafeLeft", "Sidestep uses the directional clip")
	player.set_server_input(Vector2.ZERO, false, false, 0.0, 0.0, Vector2.ZERO, true)
	await _frames(17)
	_check(dex.animator.current_animation == &"CrouchIdle", "Crouching samples Dex's own stance")
	player.set_server_input(Vector2.ZERO, false, false, 0.0, 0.0)
	await _frames(15)
	player.set_server_input(Vector2.ZERO, false, true, 0.0, 0.0)
	var clips: Dictionary[StringName, bool] = {}
	for frame: int in 68:
		await process_frame
		clips[dex.animator.current_animation] = true
	player.set_server_input(Vector2.ZERO, false, false, 0.0, 0.0)
	_check(clips.has(&"JumpStart") and clips.has(&"Fall") and clips.has(&"Land") and player.is_on_floor(),
		"Jump, airborne and landing clips follow the real floor state")
	await _frames(20)
	_check(dex.animator.current_animation == &"Idle", "Dex returns to idle after landing")


func _check_weapon(player: CharacterBody3D, dex: DexVisual, kind: PistolWeapon.Kind) -> void:
	var weapon: PistolWeapon = player.WEAPON_VIEWS[kind].instantiate()
	player.equip_pistol(weapon, true)
	await _frames(3)
	_check(dex.animator.current_animation == &"Draw", "Dex animates drawing " + weapon.display_name)
	await _frames(42)
	var hands: PistolHands = player._pistol_hands
	var torso: Mesh = player._first_person_torso.mesh
	var has_vest := false
	for surface: int in torso.get_surface_count():
		has_vest = has_vest or torso.surface_get_material(surface).resource_name == "M_VestNylon"
	_check(hands._body_sweater.name == &"CH_Hoodie" and has_vest,
		"Dex keeps his hoodie sleeves and puffer vest in first person")
	var full := weapon.capture_travel_state().ammo
	player._handle_captured_fire_press()
	await _frames(30)
	player._handle_fire_release()
	_check(weapon.capture_travel_state().ammo == full - 1, "Dex fires " + weapon.display_name)
	player.server_reload_weapon()
	await _frames(10)
	_check(dex.animator.current_animation == &"Reload", "Dex plays the authored reload with " + weapon.display_name)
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
