extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var room := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(room)
	current_scene = room
	room.play_offline()
	for frame: int in 4:
		await physics_frame
	var npc := room.get_node("SalesAssistant") as Node3D
	var authored := npc.global_transform
	var animator := npc.find_child("AnimationPlayer", true, false) as AnimationPlayer
	assert(animator.is_playing() and String(animator.current_animation).begins_with("Idle"), "Sales assistant plays her authored idle")
	var controller := npc.get_node("DamageHitboxes") as HumanoidHitboxController
	var skeleton := controller.get_skeleton()
	assert(skeleton.get_bone_count() == 56, "Humanoid and ring-box helper bones import")
	assert(skeleton.get_bone_pose_scale(skeleton.find_bone("RingBox")).x < 0.01, "Ring box stays hidden during idle")
	npc.apply_weapon_damage(1000, "head")
	for frame: int in 90:
		await physics_frame
	assert(npc.is_dead() and npc.get_node("Ragdoll").is_active(), "Sales assistant uses shared death physics")
	assert(room.restart_round(), "Room restarts with sales assistant")
	await physics_frame
	assert(not npc.is_dead() and npc.global_position.distance_to(authored.origin) < 0.01, "Restart restores sales assistant")
	print("Sales assistant smoke: PASS")
	quit()
