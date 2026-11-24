extends SceneTree
## Godot --headless --fixed-fps 60 --path . --script res://tests/undercover_detective_smoke.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(2215)
	await _check_preview()
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	var population := current_scene.get_node("Population")
	var player := population.get_node("../TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	player.set_process(false)
	player.global_position = Vector3(-4.0, 0.17, -10.0)
	await population.population_ready
	var actor := population.actors.get(&"detective") as AuirelDetective
	_check(actor != null, "The detective is a separate ambient role in Auirel")
	if actor != null:
		await _check_patrol(actor)
		await _check_response(population, actor, player)
		await _check_recovery(actor)
	print("Undercover detective smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_preview() -> void:
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	var detective := current_scene.get_node("UndercoverDetective") as UndercoverDetective
	var interaction := detective.get_node("CollisionBody")
	var player := current_scene.get_node("TestPlayer") as CharacterBody3D
	var seen: Array[StringName] = [detective.active_clip()]
	for index: int in range(1, UndercoverDetective.CLIP_ORDER.size()):
		interaction.interact(player)
		detective._animation_player.advance(0)
		seen.append(detective.active_clip())
	_check(seen == UndercoverDetective.CLIP_ORDER,
		"Test Room interaction previews all 17 supplied clips in order (%s)" % [seen])
	for clip: StringName in [&"Idle", &"Walk", &"Run", &"Aim", &"ArmedIdle", &"ArmedWalk", &"KnockedOut"]:
		_check(detective._animation_player.get_animation(clip).loop_mode != Animation.LOOP_NONE, "%s loops" % clip)
	detective.play_animation(&"ShowBadge")
	detective._animation_player.advance(0.0)
	detective._animation_player.seek(0.8, true)
	await _frames(3)
	_check(detective._badge_hand.visible and not detective._badge_belt.visible, "The badge leaves his belt and appears in his hand")
	detective._animation_player.seek(1.87, true)
	await _frames(3)
	_check(not detective._badge_hand.visible and detective._badge_belt.visible, "The badge returns to his belt")


func _check_patrol(actor: AuirelDetective) -> void:
	var first := actor.global_position
	var previous := first
	var connected := true
	for stop: Marker3D in actor.profile.get_children():
		var point := actor.navigation.nearest(stop.global_position, true)
		connected = connected and point.is_finite() and point.distance_to(stop.global_position) < 0.65
		connected = connected and not actor.navigation.path(previous, point, true).is_empty()
		previous = point
	_check(connected and not actor.navigation.path(previous, first, true).is_empty(),
		"Every authored stop connects to the public patrol loop")

	var north := false
	var west := false
	var returned := false
	var public := true
	for frame: int in 13300:
		await physics_frame
		var point := actor.global_position
		north = north or point.z < -16.0
		west = west or point.x < -34.0
		public = public and point.y > -0.10 and actor.navigation.is_public(point)
		if north and west and point.distance_to(first) < 0.9:
			returned = true
			break
	_check(returned and public, "Live patrol reaches the east avenue and west district, then returns without leaving public routes")


func _check_response(population: Node3D, actor: AuirelDetective, player: CharacterBody3D) -> void:
	for other: AuirelAmbientActor in population.actors.values():
		if other != actor:
			other.set_physics_process(false)
	actor.detective.gun.loading_audio.stream = null
	actor.detective.gun.cylinder_audio.stream = null
	var start := Vector3(24.0, 0.16, -3.45)
	actor.global_position = start
	actor.rotation.y = PI * 0.5
	actor._face = Vector3.RIGHT
	actor._moving = false
	actor._remaining = 10.0
	player.global_position = start + Vector3.RIGHT * 8
	await _frames(3)
	_check(actor.interact(player), "A peaceful interaction reveals his badge")
	await _frames(48)
	_check(actor.detective._badge_hand.visible and not actor.detective.gun_drawn, "Badge interaction keeps the revolver holstered")
	await _frames(175)
	actor.global_position = start
	actor.rotation.y = PI * 0.5

	var origin := player.global_position + Vector3.UP * 1.2
	var blocker := _make_cover(start + Vector3(3.0, 1.2, 0))
	await _frames(3)
	population.report_shot(origin, player)
	await _frames(8)
	_check(actor.mode == &"investigate" and actor._suspect == null and actor.current_action == &"Run",
		"He runs to investigate gunfire without identifying a shooter hidden behind cover")
	var shots: Array[Vector3] = []
	var heard := [false]
	actor.detective.gun.shot_fired.connect(shots.append)
	actor.detective.gun.shot_fired.connect(func(_origin: Vector3) -> void:
		heard[0] = heard[0] or actor.detective.gun.shot_audio.playing)
	await _frames(55)
	_check(shots.is_empty() and is_equal_approx(player._health, player.maximum_health),
		"He does not shoot at the unwitnessed disturbance")
	blocker.queue_free()
	await _frames(4)
	actor.rotation.y = PI * 0.5
	var handgun := preload("res://scenes/objects/pistol_weapon.tscn").instantiate() as PistolWeapon
	player.equip_pistol(handgun)
	handgun.shot_audio.stream = null
	await _frames(4)
	handgun.pull_trigger()
	handgun.release_trigger()
	await _frames(132)
	_check(actor.mode == &"combat" and actor.detective.gun_drawn and not shots.is_empty(),
		"A witnessed player shot triggers draw, aim and return fire")
	_check(player._health < player.maximum_health and actor.detective.gun.revolver.ammo < 6,
		"An NPC round spends one chamber and damages the player through shared hit detection")
	_check(heard[0], "A confirmed detective shot starts the spatial shot sound")

	var cloud := GrenadeBurst.new()
	cloud.kind = GrenadeModel.Kind.SMOKE
	cloud.position = actor.global_position.lerp(player.global_position, 0.50)
	cloud._age = 1.2
	current_scene.add_child(cloud)
	var cloud_audio := cloud.get_child(0) as AudioStreamPlayer3D
	cloud_audio.stop()
	var count := shots.size()
	await _frames(92)
	_check(shots.size() == count, "A smoke cloud in the line of sight prevents return fire")
	cloud.queue_free()
	await _frames(3)

	actor.detective.gun.revolver.restore_load(0, 0)
	var started_reload := false
	for frame: int in 180:
		await physics_frame
		started_reload = started_reload or actor.detective.gun.revolver.is_reloading()
		if actor.detective.gun.revolver.ammo == CartoonRevolver.CAPACITY:
			break
	_check(started_reload and actor.detective.gun.revolver.ammo == CartoonRevolver.CAPACITY,
		"The detective reloads an empty cylinder before firing again")

	count = shots.size()
	actor.detective.apply_grenade_flash(1.0)
	await _frames(90)
	_check(shots.size() == count, "A blinded detective cannot fire")
	var cover := _make_cover(actor.global_position.lerp(player.global_position, 0.52) + Vector3.UP * 1.25)
	await _frames(255)
	_check(shots.size() == count, "Solid cover blocks return fire after flash recovery")
	cover.queue_free()
	player.global_position = Vector3(-30, 0.17, 8.0)
	await _frames(490)
	_check(actor.mode == &"routine" and actor._suspect == null and not actor.detective.gun_drawn,
		"He holsters the revolver and resumes patrol after losing a suspect")


func _check_recovery(actor: AuirelDetective) -> void:
	actor.apply_weapon_damage(10.0, "upper_torso")
	actor.detective._animation_player.advance(0.0)
	_check(actor.detective.active_clip() == &"HitReact", "A nonfatal hit plays the supplied stagger")
	actor.detective.knockout()
	await _frames(86)
	_check(actor.detective.is_knocked_out() and actor.detective.active_clip() == &"KnockedOut", "Knockout settles into the supplied downed loop")
	actor.detective.recover()
	await _frames(102)
	_check(not actor.detective.is_knocked_out() and actor.collision_layer == 1, "Get-up restores his standing capsule and routine")


func _make_cover(center: Vector3) -> StaticBody3D:
	var cover := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.22, 2.8, 3.2)
	collision.shape = box
	cover.add_child(collision)
	current_scene.add_child(cover)
	cover.global_position = center
	return cover


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
