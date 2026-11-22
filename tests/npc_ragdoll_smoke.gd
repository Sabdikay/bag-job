extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/npc_ragdoll_smoke.gd

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 0.2, 30)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position.y = -0.1
	world.add_child(floor_body)
	var player := (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
	world.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	player.position = Vector3(0, 0, 5)
	# Exercise a rig without the dedicated sprint clip.
	player._character_animation_player.remove_animation_library(&"sprint")
	player.locomotion_animation = &"Run_loop"
	player._update_locomotion_animation()
	_check(player._character_animation_player.current_animation == player._resolve_animation_name(&"Walk_loop"), "Missing run clip falls back to the real walk clip")
	_check(player._character_animation_player.speed_scale > 1.0, "Sprint fallback plays faster than walking")
	for persona: String in ["officer", "security_guard"]:
		var npc := (load("res://scenes/characters/%s.tscn" % persona) as PackedScene).instantiate() as Node3D
		npc.patrol_enabled = false
		world.add_child(npc)
		await physics_frame
		var controller := npc.get_node("DamageHitboxes") as HumanoidHitboxController
		var ragdoll := npc.get_node("Ragdoll") as HumanoidRagdoll
		var head := controller.get_hitbox_by_part("head")
		var shape := head.get_node("Shape") as CollisionShape3D
		var center: Vector3 = shape.global_transform * shape.shape.get_debug_mesh().get_aabb().get_center()
		var hit: Dictionary = controller.intersect_shot(center + Vector3.BACK * 2, center + Vector3.FORWARD * 2)
		_check(not hit.is_empty() and hit.collider == head, persona + " surface query classifies the head")
		var original_shape: Shape3D = shape.shape
		shape.shape = SphereShape3D.new()
		var missing_surface: Dictionary = controller.intersect_shot(center + Vector3.BACK * 2, center + Vector3.FORWARD * 2)
		_check(missing_surface.get("collider") != head, persona + " skips authored shapes without hit-surface metadata")
		shape.shape = null
		controller.intersect_shot(center + Vector3.BACK * 2, center + Vector3.FORWARD * 2)
		shape.shape = original_shape
		var restored_hit: Dictionary = controller.intersect_shot(center + Vector3.BACK * 2, center + Vector3.FORWARD * 2)
		_check(restored_hit.get("collider") == head, persona + " valid surface queries still hit after an unavailable region")
		var miss: Dictionary = controller.intersect_shot(center + Vector3(0.5, 0, 2), center + Vector3(0.5, 0, -2))
		_check(miss.is_empty(), persona + " near-head empty space is not a hit")
		if not hit.is_empty():
			controller.spawn_injury_effect(hit.position, hit.normal, head)
			_check(controller._wound_pool[0].global_position.distance_to(hit.position) < 0.005, persona + " wound sits on the queried surface")
		npc.apply_weapon_damage(1000.0, "head")
		for frame: int in 240:
			await physics_frame
		_check(ragdoll.is_active() and not npc._animation_player.is_playing(), persona + " death stops animation and starts physics")
		var physical_head: PhysicalBone3D = ragdoll._bone_bodies[head.bone_index]
		_check(physical_head.global_position.y < 0.8 and physical_head.global_position.y > 0.0, persona + " head settles above the floor")
		controller.sync_hitboxes()
		_check(head.global_transform.is_equal_approx(physical_head.global_transform * physical_head.body_offset.affine_inverse()), persona + " damage region follows the physical bone")
		var contact_shape := physical_head.get_child(0) as CollisionShape3D
		_check(contact_shape.shape is SphereShape3D, persona + " uses a primitive head contact shape")
		for frame: int in 240:
			if ragdoll._parked:
				break
			await physics_frame
		_check(ragdoll._parked, persona + " stationary corpse leaves the dynamic solver")
		var hips: PhysicalBone3D = ragdoll._bodies[0]
		_check(not hips.global_basis.is_equal_approx(physical_head.global_basis), persona + " joints produce independent limb orientation")
		for body: PhysicalBone3D in ragdoll._bodies:
			_check(body.global_position.is_finite() and body.global_position.y > -0.1, persona + " " + body.name + " has stable floor collision")
		player.global_position = physical_head.global_position + Vector3(0, -physical_head.global_position.y, 1.5)
		var camera := player.get_node("Camera3D") as Camera3D
		camera.look_at(physical_head.global_position)
		var ray := camera.get_node("InteractionRay") as RayCast3D
		ray.force_raycast_update()
		var target := ray.get_collider() as CorpseBone
		_check(target != null, persona + " corpse is targetable through the real interaction ray")
		if target != null:
			player.server_interact(target)
			_check(player._dragged_corpse == ragdoll and not ragdoll._parked, persona + " E wakes and drags the corpse")
			var start: Vector3 = hips.global_position
			for frame: int in 150:
				player.position.z += 0.02
				await physics_frame
			_check(hips.global_position.distance_to(start) > 0.25, persona + " dragging moves the connected corpse")
			player.server_interact(null)
			_check(player._dragged_corpse == null and ragdoll._drag_actor == null, persona + " E releases even when looking away")
		npc.reset_for_round(Transform3D.IDENTITY)
		await physics_frame
		await physics_frame
		_check(not ragdoll.is_active() and not npc.is_dead(), persona + " round reset revives and stops physics")
		_check(controller._wound_pool.is_empty(), persona + " round reset clears wounds")
		for body: PhysicalBone3D in ragdoll._bodies:
			_check(body.collision_layer == 0, persona + " reset disables corpse interaction collision")
		# A restart in the same frame as lethal damage must cancel deferred death.
		npc.apply_weapon_damage(1000.0, "head")
		npc.reset_for_round(Transform3D.IDENTITY)
		await process_frame
		_check(not ragdoll.is_active(), persona + " immediate restart cancels deferred ragdoll start")
		npc.queue_free()
		await process_frame
	world.queue_free()
	await process_frame
	print("NPC ragdoll smoke: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)
