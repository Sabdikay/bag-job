extends SceneTree
## Run with Godot --headless --path . --script res://tests/brilliant_interaction_smoke.gd

var _failures: int = 0
var _room: Node3D
var _player: CharacterBody3D
var _view: Camera3D
var _carrier: LootCarrier
var _loot: CarryableLoot


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("Headless mode: request/rule checks; capture-dependent input is checked in a graphical run.")
	var packed := load("res://scenes/greybox_test_room.tscn") as PackedScene
	_room = packed.instantiate() as Node3D
	root.add_child(_room)
	current_scene = _room
	_player = _room.get_node("TestPlayer") as CharacterBody3D
	_view = _player.get_node("Camera3D") as Camera3D
	_carrier = _view.get_node("LootCarrier") as LootCarrier
	_loot = _room.get_node("Props/Brilliant") as CarryableLoot
	for loot_path: NodePath in [NodePath("Props/MoneyBag")]:
		var money_loot := _room.get_node_or_null(loot_path) as CarryableLoot
		_check(money_loot != null, "%s is carryable loot" % loot_path)
		if money_loot != null:
			_check(not money_loot.display_name.is_empty(), "%s has a pickup name" % loot_path)
	for cash_name: String in ["BanknoteStack", "BanknoteSingle"]:
		_check(_room.get_node("Props/MoneyDisplay/" + cash_name) is LooseCashPickup,
			"Small cash uses pocket collection, not two-handed carry")
	var money_bag := _room.get_node("Props/MoneyBag") as CarryableLoot
	if money_bag != null:
		_check(
			_loot.global_position.y > money_bag.global_position.y,
			"Diamond is displayed above the money bag"
		)
	await _frames(90)
	var skeleton := _player.find_child("Skeleton3D", true, false) as Skeleton3D
	var animation_player := _player.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var relaxed_finger_rotation := Quaternion.IDENTITY
	var finger_bone: int = -1
	_check(skeleton != null, "Player uses an animated skeleton")
	_check(animation_player != null and _has_animation_case_insensitive(
		animation_player, "walk"
	), "Player exposes an imported walk animation")
	if skeleton != null:
		finger_bone = skeleton.find_bone("RightIndexProximal")
		_check(finger_bone >= 0, "Player rig exposes individual finger bones")
		if finger_bone >= 0:
			relaxed_finger_rotation = skeleton.get_bone_pose_rotation(finger_bone)
	_player.set_physics_process(false)
	var safe := _room.get_node("Props/Safe") as OpenableSafe
	await _check_safe(safe)
	_check(_loot.continuous_cd, "Continuous collision detection is enabled")
	_check(_carrier.get_prompt(_room.get_node("Geometry/Floor")).is_empty(),
		"Ordinary geometry has no interaction prompt")
	_check(not _loot.try_pick_up(null, _view, _carrier), "Invalid actor is rejected")

	# Validate reach and line of sight independently of presentation.
	_player.position = Vector3(-3.5, 0.02, 3.0)
	_view.look_at(_loot.global_position)
	await _frames(2)
	_check(not _carrier.try_interact(_loot), "Out-of-reach pickup is rejected")
	_player.position = Vector3(-3.5, 0.02, 1.7)
	await _place_loot(Vector3(-3.5, 1.5, -0.3))
	_view.look_at(_loot.global_position)
	_check(not _carrier.try_interact(_loot), "Pickup through the divider is rejected")

	# Actual controller input dispatch, including echo and mouse-release behavior.
	await _place_loot(Vector3(-3.5, 1.139, -2.2))
	_player.position = Vector3(-3.5, 0.02, -0.3)
	_view.look_at(_loot.global_position)
	await _frames(2)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_player.call("_request_interaction")
	_check(_carrier.held_loot == _loot, "Player interaction picks up the diamond")
	_check(is_zero_approx(_loot.gravity_scale), "Gravity is suspended only during carry")
	if skeleton != null:
		await _frames(30)
		_check(finger_bone >= 0 and skeleton.get_bone_pose_rotation(finger_bone).angle_to(
			relaxed_finger_rotation
		) > 0.01, "Carrying poses the player's fingers")
	for pitch: float in [0.0, -0.65, -1.20]:
		_view.rotation.x = pitch
		await _frames(24)
		_check(_player._right_hand_target.global_position.distance_to(_loot.right_hand_grip.global_position) < 0.01
			and _player._left_hand_target.global_position.distance_to(_loot.left_hand_grip.global_position) < 0.01,
			"Both wrist targets track the diamond at pitch %.2f" % pitch)
	_view.look_at(_loot.global_position)
	_check_safe_grip_alignment(_loot)
	var echo := InputEventKey.new()
	echo.physical_keycode = KEY_E
	echo.pressed = true
	echo.echo = true
	_player.call("_unhandled_input", echo)
	_check(_carrier.held_loot == _loot, "Holding E does not immediately drop the diamond")
	await _frames(45)
	_check(_loot.global_position.distance_to(_loot._carry_goal()) < 0.2,
		"Diamond follows the carry target")
	_check(_carrier.get_prompt(null).contains("Drop") and _carrier.get_prompt(null).contains("Throw"),
		"Carry prompt explains drop and throw")

	var other := (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
	other.set_multiplayer_authority(2)
	_room.add_child(other)
	other.set_physics_process(false)
	other.position = _player.position + Vector3(1, 0, 0)
	var other_view := other.get_node("Camera3D") as Camera3D
	var other_carrier := other_view.get_node("LootCarrier") as LootCarrier
	_check(not _loot.try_pick_up(other, other_view, other_carrier),
		"An already-held item rejects a second carrier")
	_check(not _loot.release(other), "A different actor cannot release the item")
	other.queue_free()
	await _frames(2)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_player.call("_unhandled_input", click)
	_check(_carrier.held_loot == _loot, "Recapturing the mouse does not throw the item")
	_player.position.z = 0.35
	_view.rotation = Vector3.ZERO
	await _frames(40)
	var interact := InputEventAction.new()
	interact.action = &"interact"
	interact.pressed = true
	if DisplayServer.get_name() == "headless":
		_player.call("_request_interaction")
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_player.call("_unhandled_input", interact)
	_check(_carrier.held_loot == null, "Interaction releases without aiming at the held item")
	_check(is_equal_approx(_loot.gravity_scale, 1.0), "Drop restores gravity")
	var drop_height: float = _loot.global_position.y
	await _frames(12)
	_check(_loot.global_position.y < drop_height - 0.05, "Released diamond falls")
	await _frames(180)
	_check(_loot.global_position.y > -0.05 and _loot.global_position.y < 0.4,
		"Released diamond lands on the floor")
	# The close carry position may leave the dropped diamond beside the
	# player's capsule until they step away.
	_player.position.z += 0.8
	await _frames(4)
	_check(_player not in _loot.get_collision_exceptions(),
		"Carrier collision is restored after the item clears the player")
	_player.position = Vector3(_loot.position.x, 0.02, _loot.position.z + 1.0)
	_view.look_at(_loot.global_position)
	await _frames(2)
	_check(_carrier.try_interact(_loot), "Diamond can be picked up from the actual floor")
	_carrier.drop()

	# Throw in clear floor space, then pick up again from the floor.
	_player.position = Vector3(-6.5, 0.02, -2.8)
	_view.rotation = Vector3.ZERO
	await _place_loot(Vector3(-6.5, 1.35, -4.0))
	_check(_carrier.try_interact(_loot), "A dropped item can be picked up again")
	await _frames(20)
	var before_throw: Vector3 = _loot.global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if DisplayServer.get_name() == "headless":
		_carrier.drop(true)
	else:
		_player.call("_unhandled_input", click)
	_check(_carrier.held_loot == null, "Throw request releases the carried item")
	await _frames(15)
	_check(_loot.global_position.z < before_throw.z - 0.8, "Throw travels in the look direction")
	await _frames(180)
	_check(_loot.global_position.y > -0.05 and _loot.global_position.y < 0.4,
		"Thrown diamond collides with the floor and settles")

	# The hold target can enter a wall, but the physical item must not follow through it.
	_player.position = Vector3(-10.5, 0.02, -3.0)
	_view.rotation = Vector3(0, PI / 2.0, 0)
	await _place_loot(Vector3(-11.4, 1.3, -3.0))
	_check(_carrier.try_interact(_loot), "Pickup near a wall succeeds")
	await _frames(20)
	_player.position.x = -11.6
	await _frames(60)
	_check(_loot.global_position.x > -12.0, "Carried diamond does not pass through the wall")
	_carrier.drop(true)
	await _frames(60)
	_check(_loot.global_position.x > -12.0, "Thrown diamond does not tunnel through the wall")

	# Reset releases first, preventing the player from teleporting a held valuable.
	_player.position = Vector3(-6.5, 0.02, -2.8)
	_view.rotation = Vector3.ZERO
	await _place_loot(Vector3(-6.5, 1.35, -4.0))
	_check(_carrier.try_interact(_loot), "Pickup before reset succeeds")
	await _frames(20)
	var before_reset: Vector3 = _loot.global_position
	_player.call("reset_to_spawn")
	await _frames(2)
	_check(_carrier.held_loot == null, "R releases the item before resetting the player")
	_check(_loot.global_position.distance_to(before_reset) < 0.3,
		"R leaves the diamond at the release location")
	await _place_loot(Vector3(-6.5, -6.0, -4.0))
	await _frames(4)
	var loot_spawn := _loot.recovery_anchor
	_check(_loot.global_position.distance_to(loot_spawn.global_position) < 0.20,
		"Lost diamond returns to its configured recovery anchor")

	_loot.set_multiplayer_authority(2)
	_check(not _carrier.try_interact(_loot), "Non-host loot authority is rejected")
	_loot.set_multiplayer_authority(1)
	_player.position = Vector3(-6.5, 0.02, -2.8)
	money_bag.global_transform = Transform3D(Basis.IDENTITY, Vector3(-6.5, 1.1, -3.7))
	money_bag.linear_velocity = Vector3.ZERO
	money_bag.angular_velocity = Vector3.ZERO
	money_bag.sleeping = false
	await _frames(2)
	_view.look_at(money_bag.global_position)
	_check(_carrier.try_interact(money_bag), "Player picks up the money bag for the grip check")
	await _frames(45)
	_check_safe_grip_alignment(money_bag)
	_carrier.drop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("Brilliant interaction smoke check: %s" % ("PASS" if _failures == 0 else "%d FAILURES" % _failures))
	quit(0 if _failures == 0 else 1)


func _check_safe(safe: OpenableSafe) -> void:
	var local_loot: Vector3 = safe.to_local(_loot.global_position)
	_check(not _loot.freeze and local_loot.y > 0.23 and local_loot.y < 0.35,
		"Diamond settles on the safe floor under gravity")
	_check(not safe.request_open(_player), "Opening from out of reach is rejected")

	var before_carry: Vector3 = safe.global_position
	var left_handle := safe.get_handle(&"LeftHandle")
	_player.global_position = safe.global_position + Vector3(-1.4, 0.02, 0)
	_view.look_at(left_handle.global_position)
	await _frames(2)
	_player.call("_request_interaction")
	_check(safe.get_carrier_count() == 1, "Interacting with the side wall starts carrying the safe")
	for frame: int in range(145):
		_player.global_position = safe.global_position + Vector3(-1.4, 0.02, 0)
		_player.velocity = Vector3.BACK
		await physics_frame
	safe.release_carrier(_player)
	_player.velocity = Vector3.ZERO
	local_loot = safe.to_local(_loot.global_position)
	_check(safe.global_position.z > before_carry.z + 1.5 and absf(local_loot.z) < 0.6
		and local_loot.y > 0.14, "Carrying moves the safe and its loose diamond stays inside")

	var lock := safe.get_node("Lock") as Area3D
	var pivot := safe.get_node("Model/Safe Body/Door Pivot") as Node3D
	var wheel := pivot.get_node("Handwheel Pivot") as Node3D
	var door := safe.get_node("DoorCollision") as CollisionShape3D
	_player.global_position = safe.global_position + Vector3(-0.6, 0.02, 2.05)
	_view.look_at(lock.global_position)
	await _frames(2)
	_check(not _loot.can_pick_up(_player, _view), "Closed safe blocks pickup of the diamond")
	_player.call("_request_interaction")
	await _frames(52)
	_check(absf(wheel.rotation.z) > 0.25 and absf(pivot.rotation.y) < 0.01,
		"Lock interaction turns the handwheel before the door moves")

	await _frames(240)
	var blocked_time: float = safe.opening_time
	await _frames(3)
	_check(is_equal_approx(safe.opening_time, blocked_time) and absf(pivot.rotation.y) < 1.5,
		"Opening pauses when the player obstructs the door")
	_player.global_position = safe.global_position + Vector3(-0.6, 0.02, 2.55)
	await _frames(150)
	_check(is_equal_approx(pivot.rotation.y, PI / 2.0) and door.basis.is_equal_approx(pivot.basis),
		"Door and its collider reach the open pose after the player clears the swing")
	_view.look_at(_loot.global_position)
	await _frames(2)
	_check(_carrier.try_interact(_loot), "Diamond can be picked up through the open doorway")
	_carrier.drop()


func _check_safe_grip_alignment(item: CarryableLoot) -> void:
	_check(_player._loot_grip_weight > 0.8, item.display_name + " engages both wrists once aligned and reachable")
	var pose := item.global_transform
	for axis: Vector3 in [Vector3.UP, Vector3.RIGHT]:
		item.global_basis = pose.basis.rotated(axis, PI)
		_player._update_hand_ik(null, 1.0 / 60.0)
		_check(is_zero_approx(_player._loot_grip_weight),
			item.display_name + " releases IK contact while facing backwards or upside down")
		var left := _player.to_local(_player._left_hand_target.global_position)
		var right := _player.to_local(_player._right_hand_target.global_position)
		_check(left.x < -0.25 and right.x > 0.25 and _player._loot_reach_weight > 0.8,
			item.display_name + " keeps both hands open in their approach positions while turning")

	item.global_transform = pose


func _place_loot(position: Vector3) -> void:
	_carrier.drop()
	_loot.global_transform = Transform3D(Basis.IDENTITY, position)
	_loot.linear_velocity = Vector3.ZERO
	_loot.angular_velocity = Vector3.ZERO
	_loot.sleeping = false
	await _frames(2)


func _frames(count: int) -> void:
	for frame: int in range(count):
		await physics_frame
	await process_frame


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		_failures += 1
		push_error("FAIL: " + description)


func _has_animation_case_insensitive(player: AnimationPlayer, partial_name: String) -> bool:
	for animation_name: StringName in player.get_animation_list():
		if String(animation_name).to_lower().contains(partial_name.to_lower()):
			return true
	return false
