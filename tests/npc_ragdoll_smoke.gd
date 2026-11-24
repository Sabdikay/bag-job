extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/npc_ragdoll_smoke.gd

const PlayerSettings := preload("res://scripts/game_settings.gd")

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
	# The fallback belongs to CoolGuy. A saved Heist Robber preference
	# otherwise selects a different animator and a native run clip.
	var settings := root.get_node("GameSettings") as PlayerSettings
	var preferred_avatar := settings.player_avatar
	settings.player_avatar = PlayerSettings.Avatar.COOL_GUY
	world.add_child(player)
	settings.player_avatar = preferred_avatar
	player.set_physics_process(false)
	player.set_process(false)
	player.position = Vector3(0, 0, 5)
	# Exercise a rig without the dedicated sprint clip.
	var animator: AnimationPlayer = player._character_animation_player
	if animator.has_animation_library(&"sprint"):
		animator.remove_animation_library(&"sprint")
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
			_check(not controller._wound_pool.is_empty() and controller._wound_pool[0].visible,
				persona + " wound is visible on the queried mesh")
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
			for frame: int in 120:
				await physics_frame
			var start: Vector3 = hips.global_position
			for motion: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				var player_start: Vector3 = player.global_position
				player.velocity = Vector3.ZERO
				player._server_movement = motion
				for frame: int in 100:
					player._simulate_server_movement(1.0 / 60.0)
					await physics_frame
				var moved := (player.global_position - player_start).dot(Vector3(motion.x, 0.0, motion.y))
				_check(moved > 0.10, persona + " hold permits input " + str(motion))
				var gap := (ragdoll._chest.global_position - player.global_position).slide(Vector3.UP)
				_check(gap.dot(-player.global_basis.z) > 0.19, persona + " body stays ahead of the player")
			player._server_movement = Vector2.ZERO
			var open_speed := ragdoll.limit_drag_velocity(player, Vector3.FORWARD).length()
			var obstacle := StaticBody3D.new()
			var obstacle_shape := CollisionShape3D.new()
			var obstacle_box := BoxShape3D.new()
			obstacle_box.size = Vector3(3.0, 2.0, 0.2)
			obstacle_shape.shape = obstacle_box
			obstacle.add_child(obstacle_shape)
			var front := minf(ragdoll._chest.global_position.z, hips.global_position.z)
			obstacle.position = Vector3(hips.global_position.x, 1.0, front - 0.29)
			world.add_child(obstacle)
			await physics_frame
			var limited := ragdoll.limit_drag_velocity(player, Vector3.FORWARD)
			_check(limited.length() < open_speed * 0.65, persona + " player brakes when the held body approaches a wall")
			obstacle.queue_free()
			await process_frame

			var heading := player.rotation.y
			player.rotation.y += PI
			_check(is_zero_approx(ragdoll.get_drag_walk_factor(player)),
				persona + " a sharp turn waits for the body to follow")
			player.rotation.y = heading

			_check(hips.global_position.distance_to(start) > 0.15, persona + " dragging moves the connected corpse")
			var right_grip := ragdoll.get_underarm_grip(true)
			var left_grip := ragdoll.get_underarm_grip(false)
			var chest_basis := ragdoll._chest.global_basis
			for rotation_axis: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.FORWARD]:
				ragdoll._chest.global_basis = chest_basis.rotated(rotation_axis, PI)
				var reversed_right := ragdoll.get_underarm_grip(true)
				var reversed_left := ragdoll.get_underarm_grip(false)
				_check(reversed_right.basis.is_equal_approx(right_grip.basis)
					and reversed_left.basis.is_equal_approx(left_grip.basis)
					and (reversed_right.origin - reversed_left.origin).dot(player.global_basis.x) > 0.25,
					persona + " reversed corpse pose keeps wrist roll and hand sides")
			ragdoll._chest.global_basis = chest_basis

			player._update_hand_ik(null, 1.0 / 60.0)
			_check(player._right_hand_target.global_transform.is_equal_approx(right_grip)
				and player._left_hand_target.global_transform.is_equal_approx(left_grip),
				persona + " both player hands target their respective underarms")

			var facing := ((ragdoll._chest.global_basis * ragdoll._chest_rest_basis.inverse()).z).normalized()
			_check(right_grip.origin.distance_to(left_grip.origin) > 0.25
				and right_grip.origin.y > hips.global_position.y + 0.15
				and facing.dot(-player.global_basis.z) > 0.6,
				persona + " underarm hold raises the shoulders and faces the body forward")
			player.server_interact(null)
			_check(player._dragged_corpse == null and ragdoll._drag_actor == null, persona + " E releases even when looking away")
		for frame: int in 360:
			if ragdoll._parked:
				break
			await physics_frame
		_check(ragdoll._parked, persona + " returns to rest after release")
		player.global_position = Vector3(hips.global_position.x, 0.0, hips.global_position.z - 0.31)
		player._push_nearby_corpses(Vector3.BACK, 1.0 / 60.0)
		_check(not ragdoll._parked, persona + " foot contact wakes a released corpse")
		var push_start := hips.global_position
		for frame: int in 90:
			player.global_position = Vector3(hips.global_position.x, 0.0, hips.global_position.z - 0.31)
			player._push_nearby_corpses(Vector3.BACK, 1.0 / 60.0)
			await physics_frame
		_check(hips.global_position.z > push_start.z + 0.10, persona + " walking pushes the body along the floor")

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
		var wall := StaticBody3D.new()
		var wall_collider := CollisionShape3D.new()
		var wall_box := BoxShape3D.new()
		wall_box.size = Vector3(6.0, 3.0, 0.5)
		wall_collider.shape = wall_box
		wall.add_child(wall_collider)
		wall.position = Vector3(0, 1.5, 0.35)
		world.add_child(wall)
		await physics_frame
		npc.apply_weapon_damage(1000.0, "head")
		await process_frame
		await physics_frame
		_check(npc.position.z < -0.025, persona + " clears the wall before simulating intersecting limbs")
		for frame: int in 240:
			await physics_frame
		_check(physical_head.global_position.z < 0.1 and physical_head.global_position.y < 0.8,
			persona + " falls on the original side of the wall")
		var peak_hips_y := hips.global_position.y
		for frame: int in 120:
			player.global_position = Vector3(hips.global_position.x, 0.0, hips.global_position.z - 0.31)
			player._push_nearby_corpses(Vector3.BACK, 1.0 / 60.0)
			await physics_frame
			peak_hips_y = maxf(peak_hips_y, hips.global_position.y)
		_check(peak_hips_y < 0.8, persona + " stays low when pushed against a wall")
		var skeleton := controller.get_skeleton()
		var wrist := skeleton.find_bone("RightHand")
		var detached_pose := ragdoll.get_bone_pose(wrist)
		detached_pose.origin += Vector3(2.0, 0.0, 0.0)
		ragdoll._remote_pose.poses[wrist] = detached_pose
		await skeleton.skeleton_updated
		_check(skeleton.get_bone_pose_position(wrist).is_equal_approx(skeleton.get_bone_rest(wrist).origin),
			persona + " skinning preserves wrist length even when the physical pose separates")
		ragdoll._remote_pose.poses.erase(wrist)
		wall.queue_free()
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
