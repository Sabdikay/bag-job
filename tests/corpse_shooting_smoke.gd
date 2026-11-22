extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(30, 0.2, 30)
	collision.shape = floor_shape
	floor_body.add_child(collision)
	floor_body.position.y = -0.1
	world.add_child(floor_body)
	var player := (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
	world.add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	player.position = Vector3(0, 0, 4)
	var npc := (load("res://scenes/characters/officer.tscn") as PackedScene).instantiate() as Node3D
	npc.patrol_enabled = false
	world.add_child(npc)
	npc.apply_weapon_damage(1000, "head")
	for frame: int in 240:
		await physics_frame
	var corpse := npc.get_node("DamageHitboxes") as HumanoidHitboxController
	var shooter := player.get_node("DamageHitboxes") as HumanoidHitboxController
	var head_shape := corpse.get_hitbox_by_part("head").get_node("Shape") as CollisionShape3D
	for path: String in ["res://scenes/objects/pistol_weapon.tscn", "res://scenes/objects/ar15_weapon.tscn"]:
		var weapon := (load(path) as PackedScene).instantiate() as PistolWeapon
		world.add_child(weapon)
		weapon.activate(player)
		weapon.shot_audio.stream = null
		await process_frame
		corpse.sync_hitboxes()
		var center := head_shape.global_transform * head_shape.shape.get_debug_mesh().get_aabb().get_center()
		var pose := Transform3D.IDENTITY
		var eye := Vector3.ZERO
		var found := false
		# Find a real close-range angle where the old surface query selects
		# the shooter's skin before the corpse despite the physics exclusions.
		for x: int in range(-5, 6):
			for z: int in range(-5, 6):
				player.position = Vector3(center.x + x * 0.12, 0, center.z + z * 0.12)
				eye = player.camera.global_position
				var direction := (center - eye).normalized()
				var up := Vector3.RIGHT if absf(direction.dot(Vector3.UP)) > 0.95 else Vector3.UP
				pose = Transform3D(Basis.looking_at(direction, up), eye + direction * 0.45)
				var start := weapon._get_bore_start(pose.origin, direction, eye)
				var end := pose.origin + direction * 100
				var own_hit := shooter.intersect_shot(start, end)
				var corpse_hit := corpse.intersect_shot(start, end)
				if not own_hit.is_empty() and not corpse_hit.is_empty() and start.distance_squared_to(own_hit.position) < start.distance_squared_to(corpse_hit.position):
					found = true
					break
			if found:
				break
		assert(found, "Regression uses an angle that crosses the shooter's skin")
		var marks_before := corpse._wound_pool.size()
		var health: float = player._health
		for shot: int in 10:
			weapon._on_fired(pose, pose.origin, eye)
		assert(player._health == health and not player._is_dead, "Corpse shots cannot damage or kill the shooter")
		assert(player._injuries.remaining == 0 and player._injuries._wounds.is_empty(), "Self surfaces cannot start bleeding or injuries")
		assert(corpse._wound_pool.size() > marks_before, "Shots still reach the corpse")
		print("PASS: safe close corpse shots with " + weapon.display_name)
		weapon.deactivate()
		weapon.queue_free()
		await process_frame
	print("Corpse shooting smoke: PASS")
	quit()
