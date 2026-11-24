extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/street_dealer_wounds_smoke.gd

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	var room := current_scene as NetworkWorld
	room.play_offline()
	var actor := room.get_node("StreetDealer") as Node3D
	actor.patrol_enabled = false
	var controller := actor.get_node("DamageHitboxes") as HumanoidHitboxController
	var shooter := room.get_node("TestPlayer") as CharacterBody3D
	shooter.set_physics_process(false)
	var rifle := (load("res://scenes/objects/ar15_weapon.tscn") as PackedScene).instantiate() as PistolWeapon
	shooter.equip_pistol(rifle)
	await physics_frame
	var head := controller.get_hitbox_by_part("head")
	var shape := head.get_node("Shape") as CollisionShape3D
	var standing := shape.global_transform * shape.shape.get_debug_mesh().get_aabb().get_center()
	var origin := standing + Vector3.RIGHT * 1.2
	rifle._on_fired(Transform3D(Basis.looking_at(standing - origin), origin))
	for frame in 240:
		await physics_frame
	var ragdoll := actor.get_node("Ragdoll") as HumanoidRagdoll
	var passed: bool = actor.is_dead() and ragdoll._parked and controller._wound_pool.size() == 1
	if controller._wound_pool.is_empty():
		push_error("Street Dealer did not receive the standing wound")
		quit(1)
		return
	var mark := controller._wound_pool[0]
	var centre := mark.to_global(mark.mesh.get_aabb().get_center())
	var physical := ragdoll._bone_bodies[head.bone_index] as PhysicalBone3D
	passed = passed and centre.distance_to(physical.global_position) < 0.25
	var old_hit := controller.intersect_shot(origin, standing - Vector3.RIGHT * 0.15)
	var corpse_point := physical.global_position
	var top := corpse_point + Vector3.UP * 0.6
	var down := controller.intersect_shot(top, corpse_point - Vector3.UP * 0.18)
	passed = passed and old_hit.is_empty() and not down.is_empty()
	rifle._on_fired(Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD), top))
	passed = passed and controller._wound_pool.size() == 2
	for part in ["upper_torso", "right_leg"]:
		var region := controller.get_hitbox_by_part(part)
		var body := ragdoll._bone_bodies[region.bone_index] as PhysicalBone3D
		var aim := body.global_position
		var eye := aim + Vector3.UP * 0.6
		var surface := controller.intersect_shot(eye, aim - Vector3.UP * 0.18)
		var previous := controller._wound_pool.size()
		rifle._on_fired(Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD), eye))
		var hit := not surface.is_empty() and controller._wound_pool.size() == previous + 1
		print(part, " surface and wound: ", hit)
		passed = passed and hit
	rifle._on_fired(Transform3D(Basis.looking_at(standing - origin), origin))
	passed = passed and controller._wound_pool.size() == 4
	print("Street Dealer standing/fallen AR-15 wounds: ", "PASS" if passed else "FAIL")
	var detach_passed := _check_detached_skeleton_update()
	print("Wound follows an attached rig and skips detached pose updates: ", "PASS" if detach_passed else "FAIL")
	quit(0 if passed and detach_passed else 1)


func _check_detached_skeleton_update() -> bool:
	var actor := Node3D.new()
	root.add_child(actor)
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	actor.add_child(skeleton)
	# The skin may be a sibling and remain visible while the rig leaves the tree.
	var skin := MeshInstance3D.new()
	actor.add_child(skin)
	var controller := HumanoidHitboxController.new()
	actor.add_child(controller)
	var mark := MeshInstance3D.new()
	controller.add_child(mark)
	controller._wound_pool.append(mark)
	controller._wound_anchors[mark] = {"skin_mesh": skin, "positions": PackedVector3Array()}
	skeleton.position.x = 2.0
	skeleton.skeleton_updated.emit()
	var attached := mark.global_position.is_equal_approx(Vector3.RIGHT * 2.0)
	actor.remove_child(skeleton)
	skeleton.skeleton_updated.emit()
	var skipped := mark.global_position.is_equal_approx(Vector3.RIGHT * 2.0)
	actor.add_child(skeleton)
	skeleton.position.x = 3.0
	skeleton.skeleton_updated.emit()
	var resumed := mark.global_position.is_equal_approx(Vector3.RIGHT * 3.0)
	actor.queue_free()
	return attached and skipped and resumed
