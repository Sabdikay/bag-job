extends SceneTree
## Exercise production mesh queries, host firing, per-instance armor and the Colt pickup.

var failures := 0
var legs: Array[WeaponHit] = []



func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: ", message)
	else:
		failures += 1
		push_error(message)


func run() -> void:
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await process_frame
	var room := current_scene as NetworkWorld
	room.play_offline()
	var player := room.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	var colt_pickup := room.get_node("Props/WeaponWall/M1911Pickup") as PistolPickup
	player.position = Vector3(colt_pickup.global_position.x, 0, colt_pickup.global_position.z + 1.25)
	player.camera.look_at(colt_pickup.global_position + Vector3.UP * 0.06)
	await physics_frame
	player._request_interaction()
	var colt := colt_pickup.weapon
	check(colt.is_active() and player._pistol == colt, "E interaction equips the Colt from the weapon wall")
	if not colt.is_active():
		quit(1)
		return
	var model := colt.get_node("Recoil/M1911/Model")
	for part in ["Slide", "Frame", "Trigger", "Hammer", "Magazine", "Grip"]:
		check(model.get_node_or_null(part) is MeshInstance3D, "%s imported as a separate mesh" % part)
	var slide := model.get_node("Slide") as Node3D
	var magazine := model.get_node("Magazine") as Node3D
	var slide_rest := slide.position
	var magazine_rest := magazine.position
	colt.pull_trigger()
	colt.release_trigger()
	colt.pistol.anim.advance(.104)
	await process_frame
	check(colt.pistol.ammo == 6 and slide.position.z > slide_rest.z + .01, "Firing consumes one round and cycles the slide")
	check(colt.shot_audio.playing, "Shot starts its SFX audio stream")
	player.pistol_mount.update_pose(1.0 / 60.0, false)
	check(colt.motion.get_recoil_translation().z > 0, "Recoil spring kicks the view backward")
	check(colt.flash.visible and colt._active_casings.size() == 1, "Flash and one world casing on the shot")
	colt.reload()
	colt.pistol.anim.advance(.39)
	check(magazine.position.y < magazine_rest.y - .06 and colt.get_reload_hand_weight() > .9, "Reload moves the magazine and support hand")
	check(colt.pistol.ammo == 6, "Reload cannot credit ammo early")
	colt.pistol.anim.advance(.9)
	await process_frame
	check(colt.pistol.ammo == 7 and magazine.position.distance_to(magazine_rest) < .001, "Magazine seats and refills")
	player.pistol_mount.update_pose(1.0, true)
	var sight: Vector3 = player.camera.to_local(colt.iron_sight.global_position)
	check(Vector2(sight.x, sight.y).length() < .006, "ADS centers the iron sights")
	var other := room.get_node("Props/WeaponWall/PistolPickup") as PistolPickup
	var rifle := room.get_node("Props/WeaponWall/AR15Pickup") as PistolPickup
	var hk := room.get_node("Props/WeaponWall/HK416Pickup") as PistolPickup
	var ak := room.get_node(^"Props/WeaponWall/AK103Pickup") as PistolPickup
	var scar := room.get_node(^"Props/WeaponWall/SCARLPickup") as PistolPickup
	var eagle := room.get_node("Props/WeaponWall/DesertEaglePickup") as PistolPickup
	var revolver := room.get_node(^"Props/WeaponWall/RevolverPickup") as PistolPickup
	var vector := room.get_node(^"Props/SMGWeaponWall/UpperLeft/PickupAnchor/VectorPickup") as PistolPickup
	var mp5 := room.get_node(^"Props/SMGWeaponWall/UpperRight/PickupAnchor/MP5Pickup") as PistolPickup
	var aa12 := room.get_node(^"Props/ShotgunWeaponWall/Lower/PickupAnchor/AA12Pickup") as PistolPickup
	var remington := room.get_node(^"Props/ShotgunWeaponWall/Upper/PickupAnchor/Remington870Pickup") as PistolPickup
	var pickups: Array[PistolPickup] = [other, colt_pickup, rifle, hk, ak, eagle, vector, mp5, scar, revolver]
	for pickup in [rifle, hk]:
		var gun := pickup.weapon as AR15Weapon
		check(gun.get_magazine_capacity() == 30 and gun.profile.caliber == "5.56×45 mm NATO"
			and gun.profile.base_damage == 45.0, "%s has the updated stock magazine and damage profile" % gun.display_name)
	check(other.weapon.profile.base_damage == 34.0 and mp5.weapon.profile.base_damage == 34.0
		and colt.profile.base_damage == 40.0 and vector.weapon.profile.base_damage == 40.0,
		"Sidearms and SMGs share close HP damage for each caliber")
	other.interact(player)
	rifle.interact(player)
	for step: int in 2:
		player.server_select_quick_slot(player.QuickSlot.SIDEARM)
		while player.weapon_switch_phase != player.WeaponSwitch.READY:
			await process_frame
	check(player._pistol == colt and player.capture_travel_weapon().kind == PistolWeapon.Kind.M1911, "Sidearm cycling and travel retain the Colt identity")

	# The remaining shots sample HP synchronously and can occur in the same frame.
	# Avoid queueing dozens of overlapping sounds on the asynchronous mixer.
	for equipment: PistolPickup in pickups:
		equipment.weapon.shot_audio.stop()
		equipment.weapon.shot_audio.stream = null
	aa12.weapon.shot_audio.stream = null
	remington.weapon.shot_audio.stream = null
	var actor := preload("res://scenes/characters/officer.tscn").instantiate()
	actor.patrol_enabled = false
	actor.add_child(preload("res://scenes/characters/combat_armor.tscn").instantiate())
	actor.position = Vector3(0, 22, 0)
	room.add_child(actor)
	actor._animation_player.pause()
	var armor := actor.get_node("Armor") as CombatArmor
	var ctrl := actor.get_node("DamageHitboxes") as HumanoidHitboxController
	actor.leg_hit.connect(func(hit: WeaponHit) -> void: legs.append(hit))
	ctrl.sync_hitboxes()
	var chest := find_ray(ctrl, "upper_torso", true)
	var bare := find_ray(ctrl, "upper_torso", false)
	var arm := find_ray(ctrl, "left_arm", false)
	var leg := find_ray(ctrl, "left_leg", false)
	var head := find_ray(ctrl, "head", false)
	check(not chest.is_empty() and not bare.is_empty(), "Same animated chest has covered and exposed triangles")
	check(not arm.is_empty() and not leg.is_empty() and not head.is_empty(), "Arm, leg and head have distinct visible surfaces")
	if [chest, bare, arm, leg, head].has({}):
		quit(1)
		return
	for equipment: PistolPickup in pickups:
		var gun := equipment.weapon
		player._draw_weapon(gun)
		actor._health = actor.max_health
		var prior: float = actor.current_health
		armor.reset()
		shoot(gun, chest)
		var expected: float
		match gun.kind:
			PistolWeapon.Kind.PISTOL, PistolWeapon.Kind.MP5: expected = 0.11011328
			PistolWeapon.Kind.M1911, PistolWeapon.Kind.VECTOR: expected = 0.15776
			PistolWeapon.Kind.AR15: expected = 0.97368
			PistolWeapon.Kind.HK416: expected = 0.79696
			PistolWeapon.Kind.AK103: expected = 0.90224
			PistolWeapon.Kind.SCAR_L: expected = 1.0
			PistolWeapon.Kind.DESERT_EAGLE: expected = 0.39088
			PistolWeapon.Kind.REVOLVER: expected = 0.26304
		check(is_equal_approx(prior - actor.current_health, gun.profile.base_damage * expected), "%s fresh vest HP loss" % gun.display_name)
		check(is_equal_approx(armor.armor_durability, 100.0 - gun.profile.armor_damage), "%s independent vest wear" % gun.display_name)
		check_damage(gun, actor, bare, gun.profile.base_damage)

	player._draw_weapon(revolver.weapon)
	check_damage(revolver.weapon, actor, distant_ray(bare, 55.0), 31.68)

	var detective_gun := preload("res://scenes/objects/detective_revolver.tscn").instantiate() as DetectiveRevolver
	room.add_child(detective_gun)
	detective_gun.shot_audio.stream = null
	detective_gun.activate(player)
	check_damage(detective_gun, actor, bare, 12.0)
	detective_gun.queue_free()

	player._draw_weapon(rifle.weapon)
	var ar15_close := vest_hit(rifle.weapon, actor, armor, chest)
	var ar15_mid := vest_hit(rifle.weapon, actor, armor, distant_ray(chest, 34.0))
	var ar15_far := vest_hit(rifle.weapon, actor, armor, distant_ray(chest, 65.0))
	player._draw_weapon(ak.weapon)
	var ak_close := vest_hit(ak.weapon, actor, armor, chest)
	check(is_equal_approx(ar15_close.y, 32.0) and is_equal_approx(ak_close.y, 22.0)
		and ak_close.x > ar15_close.x, "AR-15 wears more vest durability up close while AK-103 deals more HP damage")
	check(ar15_close.y > ar15_mid.y and ar15_mid.y > ar15_far.y and is_equal_approx(ar15_far.y, 14.4),
		"Vest wear falls smoothly from 32 to 14.4 with muzzle distance")
	check(is_equal_approx(ar15_close.x, ar15_far.x), "Vest wear falloff leaves rifle HP damage independent")

	player._draw_weapon(colt)
	check_damage(colt, actor, bare, 40)
	var durability := armor.armor_durability
	check_damage(colt, actor, arm, 22)
	check_damage(colt, actor, leg, 26)
	check(legs.size() == 1 and legs[0].hitbox.body_part == "left_leg" and legs[0].weapon == colt.profile,
			"leg_hit carries the actual limb and firing profile")
	check(is_equal_approx(durability, armor.armor_durability), "Exposed hits leave vest durability intact")
	armor.reset()
	var last_loss := 0.0
	while armor.armor_durability > 0:
		actor._health = actor.maximum_health
		var before := armor.armor_durability
		shoot(colt, chest)
		var loss: float = actor.maximum_health - actor.current_health
		check(loss >= last_loss - .001 and armor.armor_durability < before, "Damaged vest weakens on successive shots")
		if armor.armor_durability >= before:
			break
		last_loss = loss
	check_damage(colt, actor, chest, 40)
	for equipment: PistolPickup in pickups:
		var gun := equipment.weapon
		player._draw_weapon(gun)
		actor._health = 250.0
		armor.reset()
		shoot(gun, head)
		check(is_equal_approx(actor.current_health, 50.0) and armor.armor_durability == 100, "%s head hit deals 200" % gun.display_name)
	player._draw_weapon(colt)
	actor._health = 100
	shoot(colt, head)
	check(actor.is_dead(), "Standard guard enters existing death path")
	await physics_frame
	await physics_frame
	check(actor.get_node("Ragdoll").is_active(), "Fatal shot activates existing ragdoll")
	actor.reset_for_round(actor.global_transform)
	check(actor.current_health == 100 and armor.armor_durability == 100 and not actor.is_dead(), "Reset returns fresh HP and armor")
	ctrl.sync_hitboxes()
	var neck := find_ray(ctrl, "neck", false)
	check(not neck.is_empty(), "The reset guard has an exposed neck hitbox")
	if not neck.is_empty():
		player._draw_weapon(eagle.weapon)
		shoot(eagle.weapon, neck)
		check(is_equal_approx(actor.current_health, 28.0) and actor._injuries.remaining > 0.0,
			"A Desert Eagle neck hit deals 72 HP and starts bleeding")
		shoot(eagle.weapon, neck)
		check(actor.is_dead() and actor.current_health == 0.0 and actor._injuries.remaining == 0.0,
			"A second Desert Eagle neck hit kills the 100 HP guard immediately")
	var civilian := preload("res://scenes/characters/regular_citizen.tscn").instantiate()
	civilian.position = Vector3(0, 28, 0)
	room.add_child(civilian)
	var civil_ray := find_ray(civilian.get_node("DamageHitboxes"), "upper_torso", false)
	check(not civil_ray.is_empty(), "Unarmored NPC exposes ordinary torso surfaces")
	if not civil_ray.is_empty():
		player._draw_weapon(colt)
		check_damage(colt, civilian, civil_ray, colt.profile.base_damage)
		var pump := remington.weapon as Remington870Weapon
		player._draw_weapon(pump)
		pump._pellet_random.seed = 63
		civilian._health = 200.0
		shoot(pump, distant_ray(civil_ray, -0.55))
		var pump_close_damage: float = 200.0 - civilian.current_health
		var pump_torso_cap: float = pump.profile.base_damage * pump.tuning.pellet_count
		check(pump_torso_cap == 140.0 and pump_close_damage >= 100.0 and pump_close_damage <= pump_torso_cap,
			"The close Remington 870 blast can drop a 100 HP target (%.1f HP)" % pump_close_damage)
		pump._pellet_random.seed = 63
		civilian._health = civilian.maximum_health
		shoot(pump, distant_ray(civil_ray, 29.0))
		var pump_far_damage: float = civilian.maximum_health - civilian.current_health
		check(pump_far_damage > 0.0 and pump_far_damage <= 63.001, "Distant Remington 870 pellets use the weaker damage")
		var shotgun := aa12.weapon as AA12Weapon
		player._draw_weapon(shotgun)
		shotgun._pellet_random.seed = 63
		civilian._health = civilian.maximum_health
		shoot(shotgun, distant_ray(civil_ray, 23.0))
		var far_damage: float = civilian.maximum_health - civilian.current_health
		check(far_damage > 0.0 and far_damage <= 48.001, "Distant AA-12 torso hit uses the weaker pellet damage")
		shotgun._pellet_random.seed = 63
		civilian._health = civilian.maximum_health
		shoot(shotgun, civil_ray)
		check(civilian.is_dead(), "One close AA-12 shot drops an unarmored NPC with a tight torso hit")
	legs.clear()
	room.queue_free()
	for frame in 4:
		await process_frame
	print("Weapon armor failures: ", failures)
	quit(1 if failures else 0)


func check_damage(gun: PistolWeapon, actor: Node, ray: Dictionary, expected: float) -> void:
	actor._health = actor.maximum_health
	shoot(gun, ray)
	check(is_equal_approx(actor.maximum_health - actor.current_health, expected), "Ray hit deals %.2f HP" % expected)


func vest_hit(gun: PistolWeapon, actor: Node, armor: CombatArmor, ray: Dictionary) -> Vector2:
	actor._health = actor.maximum_health
	armor.reset()
	shoot(gun, ray)
	return Vector2(actor.maximum_health - actor.current_health, armor.max_armor_durability - armor.armor_durability)


func distant_ray(ray: Dictionary, extra_distance: float) -> Dictionary:
	var direction := (ray.from as Vector3).direction_to(ray.to)
	return {"from": ray.from - direction * extra_distance, "to": ray.to}


func shoot(gun: PistolWeapon, ray: Dictionary) -> void:
	var direction: Vector3 = (ray.to - ray.from).normalized()
	gun._on_fired(Transform3D(Basis.looking_at(direction, Vector3.UP), ray.from))


func find_ray(ctrl: HumanoidHitboxController, part: String, covered: bool) -> Dictionary:
	for hb: DamageHitbox in ctrl._hitboxes:
		if hb.body_part != part:
			continue
		var shape := (hb.get_node("Shape") as CollisionShape3D).shape
		var box := shape.get_debug_mesh().get_aabb()
		for direction: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT]:
			for h: float in [0.5, 0.2, 0.8, 0.05, 0.95]:
				for w: float in [0.5, 0.2, 0.8]:
					var local := box.position + box.size * Vector3(w, h, w)
					var center := hb.to_global(local)
					var start := center + direction * 1.0
					var end := center - direction * .3
					var result := ctrl.intersect_shot(start, end)
					if result.get("collider") == hb and result.get("armor_covered", false) == covered:
						return {"from": start, "to": end}
	return {}
