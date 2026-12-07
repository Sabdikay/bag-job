extends SceneTree
## Run with --headless --fixed-fps 60.

const PLAYER := preload("res://scenes/player/test_player.tscn")
const ARM_MESH := preload("res://scripts/presentation/pistol_arm_mesh.gd")
const PlayerSettings := preload("res://scripts/game_settings.gd")

class RotationLog extends Logger:
	var invalid_rotations := 0

	func _log_error(_function: String, _file: String, _line: int, code: String, _rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if "!is_rotation()" in code:
			invalid_rotations += 1

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var rotation_log := RotationLog.new()
	OS.add_logger(rotation_log)
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	_check_scaled_sleeve(world)
	var player := PLAYER.instantiate() as CharacterBody3D
	world.add_child(player)
	player.set_physics_process(false)
	var mirror := preload("res://scenes/objects/auirel_mirror.tscn").instantiate() as Node3D
	world.add_child(mirror)
	var mirror_camera := mirror.get_node(^"Reflection/Camera3D") as Camera3D
	for avatar: int in [0, 1, 2, PlayerSettings.Avatar.COLE]:
		player._request_avatar(avatar)
		player._restart_input_blocked = false
		await process_frame
		for kind: PistolWeapon.Kind in player.WEAPON_VIEWS:
			var weapon: PistolWeapon = player.WEAPON_VIEWS[kind].instantiate()
			player.equip_pistol(weapon)
			for frame: int in 48:
				await process_frame
			await _check_hip_shot(player, weapon, mirror_camera.cull_mask)
		player.restart_for_round(Transform3D.IDENTITY)
		await process_frame
	world.queue_free()
	await process_frame
	OS.remove_logger(rotation_log)
	_check(rotation_log.invalid_rotations == 0, "Sleeve rolls and firing produce no invalid rotation errors")
	print("Body fire pose smoke: %d failures" % _failures)
	quit(1 if _failures else 0)


func _check_scaled_sleeve(world: Node3D) -> void:
	var rig := Skeleton3D.new()
	world.add_child(rig)
	var modifier := ARM_MESH.new()
	rig.add_child(modifier)
	modifier.tracksuit = true
	var arm := ARM_MESH.Arm.new()
	arm.upper = rig.add_bone(&"UpperArm")
	arm.lower = rig.add_bone(&"LowerArm")
	arm.hand = rig.add_bone(&"Hand")
	rig.set_bone_parent(arm.lower, arm.upper)
	rig.set_bone_parent(arm.hand, arm.lower)
	arm.lower_rest = Transform3D(Basis.IDENTITY, Vector3(0, 0.26, 0))
	arm.hand_rest = Transform3D(Basis.IDENTITY, Vector3(0, 0.24, 0))
	rig.set_bone_rest(arm.lower, arm.lower_rest)
	rig.set_bone_rest(arm.hand, arm.hand_rest)
	rig.reset_bone_poses()
	rig.set_bone_pose_scale(arm.upper, Vector3(1.03, 0.98, 1.01))
	rig.set_bone_pose_rotation(arm.lower, Quaternion(Vector3.BACK, 1.1))
	rig.set_bone_pose_rotation(arm.hand, Quaternion(Vector3.UP, 0.75))
	var elbow := rig.get_bone_global_pose(arm.lower).origin
	var wrist := rig.get_bone_global_pose(arm.hand).origin
	modifier._align_arm_roll(rig, arm)
	_check(elbow.is_equal_approx(rig.get_bone_global_pose(arm.lower).origin)
		and wrist.is_equal_approx(rig.get_bone_global_pose(arm.hand).origin),
		"Scaled and skewed arm bones keep their joint positions during the sleeve roll")
	rig.queue_free()


func _check_hip_shot(player: CharacterBody3D, weapon: PistolWeapon, mirror_mask: int) -> void:
	var rig: Skeleton3D = player._skeleton
	var attachment: BoneAttachment3D = player._body_pistol
	if PistolWeapon.uses_long_gun_pose(weapon.kind):
		attachment = player._body_ar15
	elif weapon.kind == PistolWeapon.Kind.REVOLVER:
		attachment = player._body_revolver
	var body_weapon: Node3D
	for child: Node in attachment.get_children():
		if child is Node3D and child.is_visible_in_tree():
			body_weapon = child
			break
	var label := "%s %s" % [player._body_model.name, weapon.display_name]
	if body_weapon == null:
		_check(false, label + " shows the equipped body weapon")
		return
	var right := rig.find_bone(&"RightHand")
	await rig.skeleton_updated
	var before := rig.get_bone_global_pose(right)
	var shot_serial: int = player.robber_fire_serial
	var peak_motion := 0.0
	var peak_turn := 0.0
	var flash_seen := false
	var sidearm := body_weapon as SidearmAction
	player._handle_captured_fire_press()
	for frame: int in 22:
		await rig.skeleton_updated
		if player.robber_fire_serial != shot_serial and player._body_shot_age < 0.20:
			var pose := rig.get_bone_global_pose(right)
			peak_motion = maxf(peak_motion, pose.origin.distance_to(before.origin))
			peak_turn = maxf(peak_turn, pose.basis.get_rotation_quaternion().angle_to(before.basis.get_rotation_quaternion()))
			if sidearm != null:
				flash_seen = flash_seen or sidearm._flash.is_visible_in_tree()
		if player.robber_fire_serial != shot_serial:
			player._handle_fire_release()
	player._handle_fire_release()
	var visible_in_mirror := false
	for mesh: GeometryInstance3D in body_weapon.find_children("*", "GeometryInstance3D", true, false):
		visible_in_mirror = visible_in_mirror or mesh.is_visible_in_tree() and (mesh.layers & mirror_mask) != 0
	_check(player.robber_fire_serial == shot_serial + 1 and not player._is_aiming_pistol()
		and visible_in_mirror and peak_motion > 0.015 and peak_turn > 0.06 and (sidearm == null or flash_seen),
		"%s shows hip-fire movement in the mirror body (%.3f m, %.3f rad)" % [label, peak_motion, peak_turn])


func _check(passed: bool, label: String) -> void:
	if passed:
		print("PASS: ", label)
	else:
		_failures += 1
		push_error(label)
