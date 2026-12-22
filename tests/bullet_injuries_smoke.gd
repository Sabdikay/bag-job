extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _dead(actor: Node3D) -> bool:
	return actor.is_dead() if actor.has_method("is_dead") else actor._is_dead


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 0.2, 30)
	collider.shape = box
	floor_body.position.y = -0.1
	floor_body.add_child(collider)
	world.add_child(floor_body)
	for path: String in ["res://scenes/characters/officer.tscn", "res://scenes/characters/security_guard.tscn", "res://scenes/characters/bouncer.tscn", "res://scenes/characters/sales_assistant.tscn", "res://scenes/characters/regular_citizen_2.tscn", "res://scenes/player/test_player.tscn"]:
		var actor := (load(path) as PackedScene).instantiate() as Node3D
		if actor is CharacterBody3D:
			actor.set_physics_process(false)
		else:
			actor.patrol_enabled = false
		world.add_child(actor)
		await physics_frame
		var controller := actor.get_node("DamageHitboxes") as HumanoidHitboxController
		var neck := controller.get_hitbox_by_part("neck")
		assert(neck != null, "Each character has a dedicated neck region")
		var injuries: BulletInjuries = actor._injuries
		var neck_shape := neck.get_node("Shape") as CollisionShape3D
		var neck_center := neck_shape.global_transform * neck_shape.shape.get_debug_mesh().get_aabb().get_center()
		var shot := controller.intersect_shot(neck_center + Vector3.BACK, neck_center + Vector3.FORWARD)
		assert(shot.get("collider") == neck, "Actual surface ray identifies a neck hit")
		neck.register_hit(shot.position, shot.normal)
		var health_before: float = actor._health
		actor.apply_weapon_damage(20.0, "neck")
		assert(not _dead(actor) and actor._health == health_before - 20.0, "A nonlethal neck hit subtracts HP")
		assert(injuries.remaining >= 10.0 and injuries.remaining <= 15.0, "Fatal bleed delay is 10–15 seconds")
		if actor is CharacterBody3D:
			assert(actor._damage_feedback._strength > 0.0, "Local player receives hit feedback")
		assert(injuries._wounds.size() == 1 and injuries._wounds[0].droplets.emitting, "Neck wound emits blood")
		for frame: int in 300:
			await physics_frame
		assert(not _dead(actor), "Victim survives the first five seconds")
		var before := injuries.remaining
		var health_mid: float = actor._health
		actor.apply_weapon_damage(0.25, "neck")
		assert(is_equal_approx(actor._health, health_mid - 0.25), "A nonlethal follow-up consumes remaining health")
		assert(injuries.remaining <= before, "Repeat neck shots cannot restart the bleed clock")
		for frame: int in 610:
			await physics_frame
		assert(_dead(actor) and injuries.remaining == 0.0, "Victim dies from the delayed bleed")
		assert(not injuries._wounds[0].droplets.emitting, "Death stops active blood emission")
		_reset(actor)
		actor.apply_weapon_damage(70.0, "neck")
		assert(not _dead(actor) and is_equal_approx(actor._health, 30.0), "First rifle neck hit starts bleeding at 30 HP")
		actor.apply_weapon_damage(70.0, "neck")
		assert(_dead(actor) and injuries.remaining == 0.0, "A lethal neck follow-up kills immediately")

		_reset(actor)
		actor.apply_weapon_damage(20, "neck")
		_reset(actor)
		assert(injuries._wounds.is_empty() and injuries.remaining == 0, "Restart clears wounds and pending fatal bleed")
		for frame: int in 910:
			await physics_frame
		assert(not _dead(actor), "A cancelled bleed cannot kill the restarted character")
		actor.apply_weapon_damage(10000.0, "neck")
		if actor is CharacterBody3D:
			assert(not _dead(actor) and actor._health == 1.0, "Player neck hits still defer death to the bleed clock")
		else:
			assert(_dead(actor) and actor._health == 0.0 and injuries.remaining == 0.0,
				"Fatal NPC neck damage kills without waiting for the bleed clock")
			await physics_frame
		_reset(actor)
		for hit: int in 24:
			neck.register_hit(neck.global_position, Vector3.BACK)
			actor.apply_weapon_damage(0.1, "neck")
		assert(injuries._wounds.size() == BulletInjuries.MAX_WOUNDS, "Repeated hits keep the wound pool bounded")
		actor.apply_weapon_damage(10000, "upper_torso")
		assert(_dead(actor), "Other lethal damage still kills immediately")
		print("PASS: injuries " + path)
		actor.queue_free()
		await physics_frame
	print("Bullet injuries smoke: PASS")
	quit()


func _reset(actor: Node3D) -> void:
	if actor.has_method("reset_for_round"):
		actor.reset_for_round(Transform3D.IDENTITY)
	else:
		actor.restart_for_round(Transform3D.IDENTITY)
