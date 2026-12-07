extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/armed_sprint_smoke.gd.

const PLAYER := preload("res://scenes/player/test_player.tscn")
const WEAPONS: Array[PackedScene] = [
	preload("res://scenes/objects/pistol_weapon.tscn"),
	preload("res://scenes/objects/ar15_weapon.tscn"),
	preload("res://scenes/objects/revolver_weapon.tscn"),
]
const STEP := 1.0 / 60.0

var _player: CharacterBody3D
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(20.0, 1.0, 100.0)
	collision.shape = slab
	floor_body.add_child(collision)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	_player = PLAYER.instantiate() as CharacterBody3D
	world.add_child(_player)
	_player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for avatar: int in [0, 1, 2, 3]:
		_player._request_avatar(avatar)
		await process_frame
		await _move(Vector2.ZERO, false, false, 5)
		await _move(Vector2.UP, true, false, 20)
		_check(_player._pistol_hands != null and _player._pistol_hands.visible and not _player.pistol_mount.visible,
			"Avatar %d sees empty hands pumping with the camera level" % avatar)
		_player._look_pitch = -1.32
		_player._apply_camera_pose(-1.32)
		await process_frame
		await process_frame
		_check(_player.locomotion_animation == &"Run_loop" and _player._first_person_torso.visible
			and _player._first_person_sleeves.visible and (_player._body_hands.layers & PlayerViewLayers.FIRST_PERSON) != 0
			and (_player.camera.cull_mask & PlayerViewLayers.UPPER_BODY) == 0,
			"Avatar %d sees the running hands, sleeves and waist while looking down" % avatar)
		await _move(Vector2.ZERO, false, false, 15)
		for scene: PackedScene in WEAPONS:
			await _check_weapon(scene.instantiate() as PistolWeapon)
		_player.restart_for_round(Transform3D.IDENTITY)
		await process_frame
	world.queue_free()
	await process_frame
	print("Armed sprint smoke: %d failures" % _failures)
	quit(1 if _failures else 0)


func _check_weapon(weapon: PistolWeapon) -> void:
	_player.equip_pistol(weapon)
	await _move(Vector2.ZERO, true, false, 20)
	_check(_player._weapon_sprint_weight == 0.0, "%s stays ready when Shift is held in place" % weapon.display_name)
	_check(_player._first_person_torso.visible, "%s keeps the waist covered whenever its first-person hands are drawn" % weapon.display_name)
	await _move(Vector2.UP, false, false, 25)
	var walking_grip := _grip_in_view(weapon)
	await _move(Vector2.UP, true, false, 25)
	var sprint_grip := _grip_in_view(weapon)
	_check(_player.locomotion_animation == &"Run_loop" and _player._weapon_sprint_weight == 1.0
		and sprint_grip.z > walking_grip.z + 0.045,
		"%s pulls its grip toward the chest during actual sprint movement" % weapon.display_name)
	var barrel := weapon.find_child("Muzzle", true, false) as Node3D
	var barrel_forward: Vector3 = -weapon.revolver.get_aim_transform().basis.z if weapon is RevolverWeapon else -barrel.global_basis.z
	_check((-_player.camera.global_basis.y).dot(barrel_forward) > 0.2,
		"%s angles down during sprint" % weapon.display_name)
	await _check_grips(weapon, true)

	var ammo := weapon.capture_travel_state().ammo
	_player._handle_captured_fire_press()
	_player._handle_fire_release()
	_check(_player._weapon_sprint_weight == 0.0 and absf(_grip_in_view(weapon).z - walking_grip.z) < 0.02,
		"%s raises its visible grip before firing" % weapon.display_name)
	await _move(Vector2.UP, true, false, 26 if weapon is RevolverWeapon else 8)
	_check(weapon.capture_travel_state().ammo == ammo - 1, "%s still fires one shot on a tap" % weapon.display_name)
	if weapon is RevolverWeapon:
		await _move(Vector2.UP, true, false, 20)
	weapon.reload()
	await _move(Vector2.UP, true, false, 20)
	_check(weapon.is_firing_or_reloading() and _player._weapon_sprint_weight == 0.0,
		"%s stays ready during reload" % weapon.display_name)
	await _move(Vector2.UP, true, false, 165 if weapon is RevolverWeapon else 85)
	_check(_player._weapon_sprint_weight == 1.0, "%s tucks again after the reload" % weapon.display_name)
	await _move(Vector2.UP, true, true, 22)
	_check(_player.is_crouching and _player._weapon_sprint_weight == 0.0, "%s leaves the sprint pose when crouching" % weapon.display_name)
	await _move(Vector2.UP, true, false, 20)
	await _move(Vector2.UP, false, false, 20)
	_check(_player._weapon_sprint_weight == 0.0 and _grip_in_view(weapon).distance_to(walking_grip) < 0.03,
		"%s returns to the walking grip when Shift is released" % weapon.display_name)
	# Headless has no captured cursor. Hold the same final ADS pose while the
	# skeleton modifiers solve, then measure both rendered elbows and wrists.
	_player.set_process(false)
	_player.pistol_mount.update_pose(2.0, true)
	_player._pistol_hands.follow(weapon)
	await _check_grips(weapon, false)
	_player.pistol_mount.reset_aim()
	_player.set_process(true)


func _check_grips(weapon: PistolWeapon, sprint: bool) -> void:
	var pose := "sprint" if sprint else "aim"
	var hands := _player.camera.get_node("PistolHands") as PistolHands
	var view_skeleton := hands.get_node("Skeleton3D") as Skeleton3D
	var body_aim: PistolBodyAim = _player._body_ar15_aim if weapon.kind == PistolWeapon.Kind.AR15 else _player._body_pistol_aim
	if weapon is RevolverWeapon:
		body_aim = _player._body_revolver_aim
	var body_skeleton := body_aim.get_skeleton()
	var view_errors: Array[float] = []
	var body_error: Array[float] = []
	var elbows_clear: Array[bool] = []
	view_skeleton.skeleton_updated.connect(func() -> void:
		for side: String in ["Right", "Left"]:
			var grip := weapon.get_right_hand_target() if side == "Right" else weapon.get_left_hand_target()
			var wrist := view_skeleton.get_bone_global_pose(view_skeleton.find_bone(side + "Hand"))
			view_errors.append(view_skeleton.to_global(wrist.origin).distance_to(grip.origin))
			var lower := view_skeleton.get_bone_global_pose(view_skeleton.find_bone(side + "LowerArm"))
			var bend: Vector3 = _player.camera.global_basis.inverse() * view_skeleton.global_basis * (lower.origin - wrist.origin)
			elbows_clear.append(bend.y < -0.04 and bend.z > 0.03 and (bend.x > 0.02 if side == "Right" else bend.x < -0.02))
	, CONNECT_ONE_SHOT)
	body_skeleton.skeleton_updated.connect(func() -> void:
		var chest := body_skeleton.get_bone_global_pose(body_skeleton.find_bone(&"Chest"))
		var hand := body_skeleton.get_bone_global_pose(body_skeleton.find_bone(&"RightHand"))
		body_error.append(chest.origin.distance_to(hand.origin))
	, CONNECT_ONE_SHOT)
	await process_frame
	await process_frame
	_check(view_errors.size() == 2 and view_errors.max() < 0.03,
		"%s retains both first-person grips during %s (%s)" % [weapon.display_name, pose, view_errors])
	_check(elbows_clear.size() == 2 and not elbows_clear.has(false),
		"%s %s elbows stay below, behind and on their side of each glove" % [weapon.display_name, pose])
	if not sprint:
		return
	_check(body_aim.sprint_weight == 1.0 and body_error.size() == 1 and body_error[0] < 0.24,
		"%s stays near the full-body chest during sprint" % weapon.display_name)


func _move(movement: Vector2, sprint: bool, crouch: bool, frames: int) -> void:
	for frame: int in frames:
		await physics_frame
		_player.set_server_input(movement, sprint, false, 0.0, 0.0, Vector2.ZERO, crouch)
		_player._simulate_server_movement(STEP)


func _grip_in_view(weapon: PistolWeapon) -> Vector3:
	return _player.camera.to_local(weapon.right_hand_grip.global_position)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
