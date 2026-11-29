extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/swat_operator_smoke.gd

const CLIPS: Array[StringName] = [
	&"Idle", &"Walk", &"Run", &"Aim", &"Fire", &"Reload", &"HandSignal", &"KneelAim", &"DoorKick",
]
const LOOPS: Array[StringName] = [&"Idle", &"Walk", &"Run", &"Aim", &"KneelAim"]

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	var room := current_scene as NetworkWorld
	var actor := room.get_node("SWATOperator") as Node3D
	var player := room.get_node("TestPlayer") as CharacterBody3D
	player.set_process(false)
	player.set_physics_process(false)
	var animator: AnimationPlayer = actor._animation_player
	var hitboxes := actor.get_node("DamageHitboxes") as HumanoidHitboxController
	var rig := hitboxes.get_skeleton()
	var prop_rig: Skeleton3D = actor._carbine_skeleton
	var mount := actor._carbine.get_parent() as BoneAttachment3D
	_check(actor.preview_clips == CLIPS, "All nine authored clips are selectable in order")
	_check(mount.bone_name == &"RightHand" and mount.get_parent() == rig, "Carbine attaches to the operator's right hand")
	_check(actor._carbine.find_children("*", "CollisionObject3D", true, false).is_empty(),
		"The carbine is a visual prop")
	for clip: StringName in CLIPS:
		_check(actor.play_animation(clip), "Select " + String(clip))
		animator.advance(0.2)
		var animation := animator.get_animation(animator.current_animation)
		_check((animation.loop_mode != Animation.LOOP_NONE) == LOOPS.has(clip), String(clip) + " retains its loop setting")
		var anim_root := animator.get_node(animator.root_node)
		for track: int in animation.get_track_count():
			var path := animation.track_get_path(track)
			_check(anim_root.get_node_or_null(NodePath(path.get_concatenated_names())) == rig
				and rig.find_bone(path.get_subname(0)) >= 0, String(clip) + " has a broken bone track: " + str(path), false)
		animator.seek(0.03, true)
		var first := _pose(rig)
		animator.seek(animation.length * 0.72, true)
		_check(_pose(rig) != first, String(clip) + " animates the operator")
		if not LOOPS.has(clip):
			animator.advance(animation.length)
			await process_frame
			var expected := "Aim" if clip == &"Fire" else "Idle"
			_check(String(animator.current_animation).trim_suffix("_runtime") == expected, String(clip) + " returns to " + expected)
	_check_prop_animation(actor, rig, prop_rig, animator)

	var spawn := actor.global_transform
	actor.reset_for_round(spawn)
	player.global_position = spawn.origin + spawn.basis.z * 1.65
	player.camera.look_at(spawn.origin + Vector3.UP)
	await physics_frame
	player._request_interaction()
	_check(String(animator.current_animation).begins_with("Walk"), "The normal player E interaction selects Walk")
	actor.apply_weapon_damage(1000.0, "head")
	await physics_frame
	await physics_frame
	_check(actor.is_dead() and actor.get_node("Ragdoll").is_active(), "The operator uses shared ragdoll death")
	actor.position += Vector3(0, 0, 0.8)
	_check(room.restart_round(), "The room can restart with the new NPC")
	await physics_frame
	await physics_frame
	_check(not actor.is_dead() and actor.global_transform.is_equal_approx(spawn) and actor._preview_index == 0
		and String(animator.current_animation).begins_with("Idle") and actor._carbine_player.current_animation == &"Idle",
		"Restart restores the operator, his spawn, and the idle carbine")
	print("SWAT operator smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_prop_animation(actor: Node3D, rig: Skeleton3D, prop_rig: Skeleton3D, animator: AnimationPlayer) -> void:
	actor.play_animation(&"Fire")
	animator.advance(0.16)
	var flash := prop_rig.find_bone(&"MuzzleFlash")
	for cue: float in [0.20, 0.40, 0.60]:
		animator.seek(cue + 0.008, true)
		actor._update_carbine()
		_check(prop_rig.get_bone_pose_scale(flash).x > 0.7, "Fire shows its flash at %.2f seconds" % cue)
		animator.seek(cue + 0.10, true)
		actor._update_carbine()
		_check(prop_rig.get_bone_pose_scale(flash).x < 0.01, "Fire hides the flash between cues")

	var magazine := prop_rig.find_bone(&"Magazine")
	var hand_magazine := rig.find_bone(&"PropMagL")
	actor.play_animation(&"Reload")
	animator.advance(0.16)
	animator.seek(1.66, true)
	actor._update_carbine()
	_check(prop_rig.get_bone_pose_scale(magazine).x < 0.01 and rig.get_bone_pose_scale(hand_magazine).x > 0.8,
		"Reload shows the replacement magazine in the operator's hand")
	animator.seek(2.10, true)
	actor._update_carbine()
	_check(prop_rig.get_bone_pose_scale(magazine).x > 0.8 and rig.get_bone_pose_scale(hand_magazine).x < 0.01,
		"Reload seats the magazine and hides the hand copy")


func _pose(rig: Skeleton3D) -> Array[Transform3D]:
	var pose: Array[Transform3D] = []
	for bone: int in rig.get_bone_count():
		pose.append(rig.get_bone_pose(bone))
	return pose


func _check(condition: bool, message: String, print_pass: bool = true) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: " + message)
	elif print_pass:
		print("PASS: " + message)
