extends SceneTree
## Add -- --capture with a renderer to save screenshots in reports/aa12/.

const Action := AA12Model.Action
const MODEL := preload("res://assets/weapons/aa12/aa12_model.tscn")
const MODULE_MENU := preload("res://scenes/ui/weapon_modules.tscn")
const RACK := ^"Props/ShotgunWeaponWall"
const PICKUP := ^"Lower/PickupAnchor/AA12Pickup"
const REPORT := "res://reports/aa12/"
const STEP := 1.0 / 60.0

var _failures := 0
var _capture := false
var _weapon: AA12Weapon
var _mount: PistolAim
var _hands: PistolHands
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var room := current_scene as NetworkWorld
	room.play_offline()
	var rack := room.get_node(RACK)
	var pickup := rack.get_node(PICKUP) as PistolPickup
	_weapon = pickup.weapon as AA12Weapon
	_player = room.get_node(^"TestPlayer") as CharacterBody3D
	var camera := _player.get_node(^"Camera3D") as Camera3D
	_mount = camera.get_node(^"PistolMount") as PistolAim
	_player.set_physics_process(false)
	_player.set_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_check(room._weapon_stands.has(pickup) and room._weapon_stands.has(rack.get_node(^"Upper/PickupAnchor/Remington870Pickup")),
		"Both shotgun bays register their pickups")
	_check_geometry()
	var target := pickup.global_position + Vector3.DOWN * 0.04
	_player.global_position = Vector3(target.x, 0, target.z + 1.50)
	camera.look_at(target)
	if _capture:
		root.size = Vector2i(1440, 810)
		root.scaling_3d_scale = 1.0
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT))
		room.get_node(^"HUD").hide()
		await _photo("rack")
	await _frames(3)
	_player._request_interaction()
	_check(pickup.taken and _player._pistol == _weapon, "Safehouse interaction equips AA-12")
	if not pickup.taken:
		quit(1)
		return
	_check(_action() == Action.DRAW and _weapon.model.view_pose.origin.y < -0.20,
		"Draw starts with the weapon lowered")
	_player.global_position = Vector3(2.2, 0, 6.0)
	_player.rotation = Vector3.ZERO
	camera.rotation = Vector3.ZERO
	_hands = _player._pistol_hands
	var shots: Array[int] = []
	_weapon.shot_fired.connect(func(_origin: Vector3) -> void: shots.append(Engine.get_physics_frames()))
	_weapon.pull_trigger()
	await _frames(8)
	_weapon.release_trigger()
	_check(shots.is_empty() and not _weapon.can_enter_ads(), "Draw gates firing and ADS")
	await _frames(36)
	_check(_action() == Action.READY and _weapon.automatic and _weapon.ammo == _weapon.tuning.capacity,
		"AA-12 draws loaded in automatic mode")
	_player.set_process(true)
	await _frames(20)
	await _check_body_pose(&"Idle_loop")
	await _check_body_pose(&"Walk_loop")
	_player.locomotion_animation = &"Idle_loop"
	_player.set_process(false)
	await _pose(false, 15)
	await _check_wrists(false, "hip")
	await _photo("hip")
	await _pose(true, 3)
	_check(_weapon.motion.ads_weight > 0.0 and _weapon.motion.ads_weight < 0.7, "ADS blends into the sight line")
	await _pose(true, 65)
	var rear := camera.to_local(_weapon.iron_sight.global_position)
	var front := camera.to_local((_weapon.model.get_node(^"FrontSightPost") as Marker3D).global_position)
	var stock := camera.to_local(_weapon.motion.to_global(_weapon.motion.stock_rear_point))
	_check(Vector2(rear.x, rear.y).length() < 0.002 and Vector2(front.x, front.y).length() < 0.002
		and front.z < rear.z and stock.z < -camera.near - 0.03, "ADS aligns both sights and clears the camera")
	await _check_wrists(true, "ADS")
	await _photo("ads")
	await _pose(false, 55)
	for frame in 6:
		_mount.record_camera_turn(Vector2(0.10, -0.022))
		await _pose(false, 1)
	var handling_displacement := _weapon.motion.position.length()
	await _pose(false, 45)
	_check(handling_displacement > 0.004 and _weapon.motion.position.length() < handling_displacement * 0.15,
		"Camera motion deflects the heavy controller and springs settle (%.4f to %.4f m)"
		% [handling_displacement, _weapon.motion.position.length()])

	var full := _weapon.tuning.capacity
	_weapon.pull_trigger()
	await _frames(2)
	_check(shots.size() == 1 and _weapon.shot_audio.playing and _weapon._active_casings.size() == 1,
		"Shot emits its cue and spawns a casing at the side port")
	await _pose(false, 3)
	_check(_weapon.motion.get_recoil_translation().z > 0.008, "The shot kicks the view model rearward")
	await _frames(21)
	_weapon.release_trigger()
	await _frames(15)
	var spacing := roundi(60.0 / _weapon.tuning.rounds_per_minute / STEP)
	_check(shots.size() == 3 and _weapon.ammo == full - 3
		and shots[2] - shots[0] == 2 * spacing and _weapon._active_casings.size() == 3,
		"Holding fire follows configured cadence and release stops the burst")
	var pellets := _weapon._get_shot_directions(Vector3.FORWARD)
	_check(pellets.size() == _weapon.tuning.pellet_count and pellets[1].angle_to(pellets[0]) > 0.02,
		"Each shot uses the configured pellet pattern")

	await _check_reload(full)
	await _check_switch_and_finish(room)
	room.queue_free()
	await process_frame
	if _capture:
		await _studio()
	print("AA-12 smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_geometry() -> void:
	var model := _weapon.model
	var receiver := model.get_node(^"Model/Receiver") as MeshInstance3D
	var drum := model.magazine.get_node(^"Rounded drum") as MeshInstance3D
	var guard := model.get_node(^"Model/Swept trigger guard") as MeshInstance3D
	var receiver_bounds := receiver.get_aabb()
	var drum_bounds := drum.get_aabb()
	_check(receiver_bounds.size.x > 0.08 and drum_bounds.size.x > 0.19 and drum_bounds.size.z > 0.09,
		"Receiver and drum have depth in the imported mesh")
	var guard_front := (model.global_transform.affine_inverse() * guard.global_transform * guard.get_aabb()).position.z
	var clearance := INF
	for frame in 101:
		model.sample(Action.RELOAD, frame / 100.0)
		for part: MeshInstance3D in model.magazine.get_children():
			if model.magazine.visible:
				var bounds := model.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
				clearance = minf(clearance, guard_front - bounds.end.z)
	model.sample(Action.READY, 0.0)
	_check(clearance > 0.005, "Drum clears the trigger guard across the entire reload (%.3f m)" % clearance)


func _check_reload(full: int) -> void:
	var rest := _weapon.model.magazine.transform
	var remaining := _weapon.ammo
	_weapon.reload()
	await _advance_reload(0.23)
	_check(_weapon.cocking_audio.playing and _weapon.ammo == remaining, "The removal cue precedes the ammo commit")
	await _advance_reload(0.32)
	_check(_weapon.model.magazine.position.y < rest.origin.y - 0.05, "The drum drops clear before swinging")
	await _check_wrists(false, "drum removal")
	await _photo("reload-out")
	await _advance_reload(0.51)
	_check(not _weapon.model.magazine.visible and _weapon.ammo == remaining,
		"The outgoing drum leaves the view during the exchange")
	await _advance_reload(0.67)
	await _check_wrists(false, "drum insertion")
	await _photo("reload-in")
	await _advance_reload(0.83)
	_check(_weapon.loading_audio.playing and _weapon.ammo == full,
		"The insertion cue and ammo commit happen when the drum seats")
	await _frames(32)
	_check(_action() == Action.READY and _weapon.model.magazine.transform.is_equal_approx(rest)
		and _weapon.get_reload_hand_weight() == 0.0, "Reload returns the drum and support hand to their rest poses")


func _check_switch_and_finish(room: NetworkWorld) -> void:
	var sidearm := room.get_node(^"Props/WeaponWall/PistolPickup") as PistolPickup
	_check(sidearm.interact(_player, false), "The sidearm uses the normal pickup path")
	_player.server_select_quick_slot(1)
	await _frames(40)
	var menu := MODULE_MENU.instantiate() as WeaponModulesMenu
	_player.add_child(menu)
	menu.module_selected.connect(_player._request_weapon_module)
	menu.open(_weapon, _player.camera, null)
	_check(menu._buttons.size() == 1 and menu._slots_by_flag.has(AA12Model.GRAPHITE_FINISH),
		"The customization menu offers the AA-12 finish")
	menu._buttons[0].pressed.emit()
	var option := menu._options.get_child(1) as Button
	option.pressed.emit()
	_check(_weapon.model._graphite_receiver.visible and not _weapon.model._receiver.visible
		and _weapon.get_module_mask() == AA12Model.GRAPHITE_FINISH
		and _player._body_aa12_model.module_mask == AA12Model.GRAPHITE_FINISH,
		"Selecting the finish updates the view and body models")
	menu.close()
	menu.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_weapon.pull_trigger()
	await _frames(2)
	_weapon.release_trigger()
	var ammo := _weapon.ammo
	_weapon.reload()
	await _advance_reload(0.34)
	_player.server_select_quick_slot(2)
	_check(_action() == Action.RECOVER and _player._pistol == _weapon, "Switching recovers a drum already in motion")
	await _frames(54)
	_check(_player._pistol == sidearm.weapon and _weapon.ammo == ammo,
		"Stow finishes the weapon switch without committing an interrupted reload")
	_player.server_select_quick_slot(1)
	await _frames(40)
	var state := _weapon.capture_travel_state()
	_check(_player._pistol == _weapon and state.ammo == ammo and state.automatic
		and state.module_mask == AA12Model.GRAPHITE_FINISH, "Slot 1 preserves AA-12 ammunition, mode and finish")
	_check(room.restart_round(), "Round restart accepts the AA-12 rack")
	await _frames(8)
	var fresh := room.get_node(RACK).get_node(PICKUP) as PistolPickup
	_check(not fresh.taken and fresh.weapon.get_module_mask() == 0, "Round restart stocks the factory AA-12")


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame
		await process_frame


func _action() -> int:
	return int(_weapon.get_action_sample().x)


func _advance_reload(progress: float) -> void:
	while _action() == Action.RELOAD and _weapon.get_action_sample().y < progress:
		await physics_frame
		await _pose(false, 1)


func _pose(ads: bool, count: int) -> void:
	for frame in count:
		_mount.update_pose(STEP, ads, false, _weapon.get_reload_hand_weight())
		_hands.follow(_weapon, _mount.get_pullback())
		await process_frame


func _check_wrists(ads: bool, label: String) -> void:
	var errors: Array[float] = []
	var skeleton := _hands._skeleton
	skeleton.skeleton_updated.connect(func() -> void:
		var support := _weapon.left_hand_grip.global_transform.interpolate_with(
			_weapon.get_reload_hand_target(), _weapon.get_reload_hand_weight())
		for side: StringName in [&"RightHand", &"LeftHand"]:
			var wrist := skeleton.get_bone_global_pose(skeleton.find_bone(side))
			var target := _weapon.right_hand_grip.global_position if side == &"RightHand" else support.origin
			errors.append(skeleton.to_global(wrist.origin).distance_to(target))
	, CONNECT_ONE_SHOT)
	await _pose(ads, 2)
	_check(errors.size() == 2 and errors.max() < 0.024, "Both wrists track %s targets (%s m)" % [label, errors])


func _check_body_pose(locomotion: StringName) -> void:
	_player.locomotion_animation = locomotion
	var skeleton := _player._skeleton as Skeleton3D
	var body := _player._body_aa12_model as AA12Model
	var errors: Array[float] = []
	await _frames(6)
	skeleton.skeleton_updated.connect(func() -> void:
		var right := skeleton.get_bone_global_pose(skeleton.find_bone(&"RightHand"))
		var left := skeleton.get_bone_global_pose(skeleton.find_bone(&"LeftHand"))
		var shoulder := skeleton.get_bone_global_pose(skeleton.find_bone(&"RightUpperArm"))
		var weapon_pose := right * body.transform
		errors.append(left.origin.distance_to(weapon_pose * body.get_support_pose().origin))
		errors.append(shoulder.origin.distance_to(weapon_pose * _weapon.motion.stock_rear_point))
	, CONNECT_ONE_SHOT)
	await _frames(2)
	_check(errors.size() == 2 and errors[0] < 0.02 and errors[1] < 0.16,
		"Body %s keeps the support wrist and stock in place (%s m)" % [locomotion, errors])


func _photo(name: String) -> void:
	if not _capture:
		return
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(REPORT + name + ".png") == OK, "Captured " + name)


func _studio() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	stage.add_child(MODEL.instantiate())
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.72
	var environment := preload("res://lighting/studio_environment.tres").duplicate() as Environment
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#869097")
	camera.environment = environment
	stage.add_child(camera)
	camera.make_current()
	for offset: Vector3 in [Vector3(1, 2, -1), Vector3(-0.7, 1.1, 0.8), Vector3(0.7, 0.1, 1.4)]:
		var lamp := DirectionalLight3D.new()
		lamp.light_energy = 0.75
		stage.add_child(lamp)
		lamp.look_at_from_position(offset, Vector3.ZERO)
	var center := Vector3(0, -0.055, -0.152)
	var angles := {
		"right": Vector3(1.65, 0, 0), "left": Vector3(-1.65, 0, 0),
		"front": Vector3(1.15, 0.40, -1.00), "rear": Vector3(-1.05, -0.24, 0.88),
		"top": Vector3(1.10, 1.70, 0.20),
	}
	for name: String in angles:
		camera.look_at_from_position(center + Vector3(angles[name]), center)
		await process_frame
		await _photo(name)
	stage.queue_free()
	await process_frame
	await RenderingServer.frame_post_draw


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		_failures += 1
		push_error(label)
