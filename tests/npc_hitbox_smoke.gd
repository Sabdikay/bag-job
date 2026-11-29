extends SceneTree
## Run with: godot --headless --path . --script res://tests/npc_hitbox_smoke.gd

var _failures: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: %s" % description)
	else:
		push_error("FAIL: %s" % description)
		_failures += 1


func _finish() -> void:
	if _failures == 0:
		print("NPC Hitbox Smoke Check: ALL TESTS PASSED")
		quit(0)
	else:
		push_error("NPC Hitbox Smoke Check: %d FAILURES" % _failures)
		quit(1)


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

	var character_scenes: Array[String] = [
		"res://scenes/characters/officer.tscn",
		"res://scenes/characters/security_guard.tscn"
	]

	for scene_path in character_scenes:
		var scene_name: String = scene_path.get_file().get_basename()
		print("\n=======================================================")
		print("TESTING CHARACTER: %s" % scene_name)
		print("=======================================================")

		var packed := load(scene_path) as PackedScene
		_check(packed != null, "%s scene loads successfully" % scene_name)
		if packed == null:
			continue

		var character: Node3D = packed.instantiate() as Node3D
		world.add_child(character)
		character.global_position = Vector3.ZERO
		await physics_frame
		await physics_frame

		var hitbox_controller: HumanoidHitboxController = character.get_node_or_null("DamageHitboxes") as HumanoidHitboxController
		_check(hitbox_controller != null, "%s has HumanoidHitboxController" % scene_name)
		if hitbox_controller == null:
			character.queue_free()
			continue

		var skeleton: Skeleton3D = hitbox_controller.get_skeleton()
		_check(skeleton != null, "%s hitbox controller successfully bound to Skeleton3D" % scene_name)

		# -------------------------------------------------------------
		# TEST A: Standing NPC - Check coverage of all required anatomical parts
		# -------------------------------------------------------------
		print("\n--- Test A: Standing Anatomical Coverage ---")
		var hitboxes: Array[Node] = character.get_node("DamageHitboxes").get_children()
		_check(hitboxes.size() >= 16, "%s has at least 16 detailed anatomical hitboxes (found %d)" % [scene_name, hitboxes.size()])

		var dss: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
		var head_hb: DamageHitbox = hitbox_controller.get_hitbox_by_part("head")
		var neck_hb: DamageHitbox = hitbox_controller.get_hitbox_by_part("neck")
		var upper_torso_hb: DamageHitbox = hitbox_controller.get_hitbox_by_part("upper_torso")
		var lower_torso_hb: DamageHitbox = hitbox_controller.get_hitbox_by_part("lower_torso")
		var left_arm_hb: DamageHitbox = hitbox_controller.get_hitbox_by_part("left_arm")
		var right_arm_hb: DamageHitbox = hitbox_controller.get_hitbox_by_part("right_arm")
		var left_leg_hb: DamageHitbox = hitbox_controller.get_hitbox_by_part("left_leg")
		var right_leg_hb: DamageHitbox = hitbox_controller.get_hitbox_by_part("right_leg")

		_check(head_hb != null, "%s has a designated Head hitbox" % scene_name)
		_check(neck_hb != null, "%s has a designated Neck hitbox" % scene_name)
		_check(upper_torso_hb != null, "%s has a designated Upper Torso hitbox" % scene_name)
		_check(lower_torso_hb != null, "%s has a designated Lower Torso hitbox" % scene_name)
		_check(left_arm_hb != null, "%s has a designated Left Arm hitbox" % scene_name)
		_check(right_arm_hb != null, "%s has a designated Right Arm hitbox" % scene_name)
		_check(left_leg_hb != null, "%s has a designated Left Leg hitbox" % scene_name)
		_check(right_leg_hb != null, "%s has a designated Right Leg hitbox" % scene_name)

		# Test direct raycast hitting each hitbox center
		for child: Node in hitboxes:
			var hb := child as DamageHitbox
			if hb == null:
				continue
			var target_pos: Vector3 = _center(hb)
			var ray_from: Vector3 = target_pos + Vector3(0.0, 0.0, 2.0)
			var ray_to: Vector3 = target_pos - Vector3(0.0, 0.0, 2.0)
			var ray := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
			ray.collision_mask = 2
			ray.collide_with_areas = true
			# Isolate each region: a nearer arm/torso may naturally occlude its center.
			for other: Node in hitboxes:
				if other is DamageHitbox and other != hb:
					ray.exclude += [(other as DamageHitbox).get_rid()]
			var hit: Dictionary = dss.intersect_ray(ray)
			_check(not hit.is_empty(), "%s hitbox %s is hittable by raycast" % [scene_name, hb.name])
			if not hit.is_empty():
				var hit_hb: DamageHitbox = hit["collider"] as DamageHitbox
				_check(hit_hb.body_part == hb.body_part, "%s hitbox %s classified correctly as '%s'" % [scene_name, hb.name, hb.body_part])

		# CRITICAL: Verify Head is NOT classified as Torso
		if head_hb != null:
			var head_target: Vector3 = _center(head_hb)
			var head_ray := PhysicsRayQueryParameters3D.create(head_target + Vector3(0.0, 0.0, 1.5), head_target - Vector3(0.0, 0.0, 1.5))
			head_ray.collision_mask = 2
			head_ray.collide_with_areas = true
			var head_hit: Dictionary = dss.intersect_ray(head_ray)
			_check(not head_hit.is_empty() and (head_hit["collider"] as DamageHitbox).body_part == "head",
				"%s shot aimed at head registers as HEAD (not torso)" % scene_name)

		# -------------------------------------------------------------
		# TEST B: Moving / Animated NPC
		# -------------------------------------------------------------
		print("\n--- Test B: Moving / Animated NPC ---")
		var anim_player: AnimationPlayer = character.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if anim_player != null and anim_player.has_animation("Walk_loop"):
			anim_player.play("Walk_loop")
			anim_player.advance(0.3)
			hitbox_controller.sync_hitboxes()
			await physics_frame

			# Verify head and limbs moved from rest pose
			var head_pos_walk: Vector3 = head_hb.global_position
			anim_player.advance(0.4)
			hitbox_controller.sync_hitboxes()
			await physics_frame
			var head_pos_walk2: Vector3 = head_hb.global_position
			_check(head_pos_walk != Vector3.ZERO and head_pos_walk2 != Vector3.ZERO,
				"%s hitboxes follow animated skeleton during walk cycle" % scene_name)

			# Turning / Rotation
			character.rotation_degrees.y = 90.0
			hitbox_controller.sync_hitboxes()
			await physics_frame
			var turned_head_target: Vector3 = _center(head_hb)
			# Raycast from side (+X because character turned 90 degrees)
			var turn_ray := PhysicsRayQueryParameters3D.create(turned_head_target + Vector3(1.5, 0.0, 0.0), turned_head_target - Vector3(1.5, 0.0, 0.0))
			turn_ray.collision_mask = 2
			turn_ray.collide_with_areas = true
			var turn_hit: Dictionary = dss.intersect_ray(turn_ray)
			_check(not turn_hit.is_empty() and (turn_hit["collider"] as DamageHitbox).body_part == "head",
				"%s hitboxes rotate accurately when character turns 90 degrees" % scene_name)
			character.rotation_degrees.y = 0.0

		# -------------------------------------------------------------
		# TEST C: Knockout, Fall, Ragdoll & Recovery
		# -------------------------------------------------------------
		print("\n--- Test C: Knockout, Death & Ragdoll Transitions ---")
		var standing_head_world_pos: Vector3 = _center(head_hb)

		# 1. Knockout / Die
		character.call("apply_weapon_damage", 100.0, "head")
		_check(character.call("is_dead"), "%s character is dead after fatal damage" % scene_name)

		# 2. Check during physical collapse
		await create_timer(0.2).timeout
		hitbox_controller.sync_hitboxes()
		await physics_frame

		# 3. Complete fall to floor
		await create_timer(2.5).timeout
		hitbox_controller.sync_hitboxes()
		await physics_frame

		# 4. Verify no stale hitboxes remain at the original standing position
		var stale_head_ray := PhysicsRayQueryParameters3D.create(standing_head_world_pos + Vector3(0.0, 0.0, 1.5), standing_head_world_pos - Vector3(0.0, 0.0, 1.5))
		stale_head_ray.collision_mask = 2
		stale_head_ray.collide_with_areas = true
		var stale_hit: Dictionary = dss.intersect_ray(stale_head_ray)
		_check(stale_hit.is_empty(), "%s NO stale hitboxes remain suspended where the NPC was standing" % scene_name)

		# 5. Verify standing obstacle CollisionBody capsule is disabled on death
		var standing_capsule_ray := PhysicsRayQueryParameters3D.create(Vector3(0.0, 1.0, 1.5), Vector3(0.0, 1.0, -1.5))
		standing_capsule_ray.collision_mask = 1
		standing_capsule_ray.collide_with_bodies = true
		var capsule_hit: Dictionary = dss.intersect_ray(standing_capsule_ray)
		_check(capsule_hit.is_empty() or capsule_hit["collider"] != character.get_node_or_null("CollisionBody"),
			"%s standing obstacle CollisionBody is disabled when NPC falls" % scene_name)

		# 6. Verify hitboxes followed the character to the floor and can be shot on the ground
		var fallen_head_world_pos: Vector3 = _center(head_hb)
		_check(fallen_head_world_pos.y < 0.75, "%s head hitbox followed body down to floor (y=%.2f)" % [scene_name, fallen_head_world_pos.y])

		var floor_head_ray := PhysicsRayQueryParameters3D.create(fallen_head_world_pos + Vector3(0.0, 1.5, 0.0), fallen_head_world_pos - Vector3(0.0, 1.5, 0.0))
		floor_head_ray.collision_mask = 2
		floor_head_ray.collide_with_areas = true
		var floor_hit: Dictionary = dss.intersect_ray(floor_head_ray)
		_check(not floor_hit.is_empty() and (floor_hit["collider"] as DamageHitbox).body_part == "head",
			"%s fallen NPC head can be shot on the ground and registers as HEAD" % scene_name)

		# Marks on a corpse follow the actual skinned triangle as the body settles.
		var visible_hit := hitbox_controller.intersect_shot(floor_head_ray.from, floor_head_ray.to)
		_check(not visible_hit.is_empty(), "%s has a rendered wound surface" % scene_name)
		if not visible_hit.is_empty():
			hitbox_controller.spawn_injury_effect(visible_hit.position, visible_hit.normal, visible_hit.collider, visible_hit)
			var wound_mark := hitbox_controller._wound_pool.back() as MeshInstance3D if not hitbox_controller._wound_pool.is_empty() else null
			_check(wound_mark != null, "%s adds a wound patch on the struck mesh" % scene_name)
			if wound_mark != null:
				await create_timer(0.2).timeout
				var anchor: Dictionary = hitbox_controller._wound_anchors[wound_mark]
				var vertices: PackedInt32Array = anchor.vertices
				var rig := hitbox_controller.get_skeleton()
				var patch: PackedVector3Array = wound_mark.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				_check(patch.size() == vertices.size(), "%s wound has one vertex per skin reference" % scene_name)
				var max_gap := 0.0
				for corner: int in mini(patch.size(), vertices.size()):
					var skin_point := rig.to_global(hitbox_controller._skinned_vertex(anchor.source, vertices[corner]))
					max_gap = maxf(max_gap, wound_mark.to_global(patch[corner]).distance_to(skin_point))
				_check(max_gap < 0.004, "%s wound vertices stay on posed skin" % scene_name)
				_check(vertices.size() > 3, "%s wound extends across neighboring skin triangles" % scene_name)
				var struck_mesh: MeshInstance3D = anchor.skin_mesh
				struck_mesh.hide()
				var next_hit := hitbox_controller.intersect_shot(floor_head_ray.from, floor_head_ray.to)
				if not next_hit.is_empty():
					hitbox_controller.spawn_injury_effect(next_hit.position, next_hit.normal, next_hit.collider, next_hit)
					var next_mark: MeshInstance3D = hitbox_controller._wound_pool.back()
					_check(next_mark != wound_mark and hitbox_controller._wound_anchors[next_mark].skin_mesh != struck_mesh,
						"%s hidden mesh cannot take the next visible wound" % scene_name)
				struck_mesh.show()


		# 8. Test recovery if supported
		if character.has_method("recover"):
			character.call("recover")
			await create_timer(0.5).timeout
			hitbox_controller.sync_hitboxes()
			await physics_frame
			_check(not character.call("is_dead"), "%s character recovered from knockout" % scene_name)
			var recovered_head_pos: Vector3 = _center(head_hb)
			_check(recovered_head_pos.y > 1.0, "%s hitboxes returned to upright standing position on recovery" % scene_name)

		character.queue_free()

	# -------------------------------------------------------------
	# TEST E: Weapon Firing and Coordinated Impact Pipeline
	# -------------------------------------------------------------
	print("\n=======================================================")
	print("TEST E: WEAPON COLLISION & DAMAGE PIPELINE")
	print("=======================================================")

	var packed_weapon := load("res://scenes/objects/pistol_weapon.tscn") as PackedScene
	_check(packed_weapon != null, "PistolWeapon scene loads")
	if packed_weapon != null:
		var shooter := CharacterBody3D.new()
		world.add_child(shooter)
		var weapon: PistolWeapon = packed_weapon.instantiate() as PistolWeapon
		world.add_child(weapon)
		weapon.activate(shooter)
		# This checks impacts, not MP3 playback during a fast headless shutdown.
		weapon.shot_audio.stream = null

		var officer_packed := load("res://scenes/characters/officer.tscn") as PackedScene
		var target_officer: Node3D = officer_packed.instantiate() as Node3D
		world.add_child(target_officer)
		target_officer.global_position = Vector3(0.0, 0.0, -3.0)
		await physics_frame
		await physics_frame

		var controller: HumanoidHitboxController = target_officer.get_node("DamageHitboxes") as HumanoidHitboxController
		controller.sync_hitboxes()

		# Shoot head directly
		var head_hb := controller.get_hitbox_by_part("head")
		var head_pos := _center(head_hb)
		var muzzle_pos := head_pos + Vector3(0.0, 0.0, 2.0)
		var muzzle_xform := Transform3D(Basis.looking_at(Vector3.FORWARD, Vector3.UP), muzzle_pos)

		var confirmed_parts: Array[String] = []
		var on_hit := func(part: String):
			confirmed_parts.append(part)
		weapon.hit_confirmed.connect(on_hit)

		# Real cover must win over the mesh query behind it.
		var cover := StaticBody3D.new()
		var cover_collision := CollisionShape3D.new()
		var cover_box := BoxShape3D.new()
		cover_box.size = Vector3(1, 1, 0.1)
		cover_collision.shape = cover_box
		cover.add_child(cover_collision)
		world.add_child(cover)
		cover.global_position = head_pos + Vector3.BACK
		await physics_frame
		await physics_frame
		weapon._on_fired(muzzle_xform)
		_check(confirmed_parts.is_empty() and not target_officer.is_dead(), "Cover blocks a headshot before the mesh surface")
		cover.queue_free()
		await physics_frame
		await physics_frame
		weapon._on_fired(muzzle_xform)
		await physics_frame

		var first_hit: String = confirmed_parts[0] if not confirmed_parts.is_empty() else ""
		_check(first_hit == "head", "Pistol shot aimed at Officer head confirms HEAD hit (got '%s')" % first_hit)
		_check(target_officer.call("is_dead"), "Headshot dealt lethal damage to Officer")
		var officer_hitboxes := target_officer.get_node("DamageHitboxes") as HumanoidHitboxController
		_check(officer_hitboxes._wound_pool.size() == 1 and officer_hitboxes._wound_pool[0].visible,
			"The actual weapon shot leaves a visible wound through the death transition")


		weapon.queue_free()
		shooter.queue_free()
		target_officer.queue_free()

	await physics_frame
	current_scene = null
	world.queue_free()
	await process_frame
	await process_frame
	_finish()


func _center(hitbox: DamageHitbox) -> Vector3:
	var shape := hitbox.get_node("Shape") as CollisionShape3D
	return shape.global_transform * shape.shape.get_debug_mesh().get_aabb().get_center()
