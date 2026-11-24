extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/grenades_smoke.gd

var _failures := 0
var _serial := 50


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _practice()
	await _physical_flight()
	await _effects()
	await _shop_and_glass()
	current_scene.queue_free()
	await process_frame
	print("Grenade smoke check: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _practice() -> void:
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	var room := current_scene as NetworkWorld
	room.play_offline()
	var player := room.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	player.set_process(false)
	var rack := room.get_node("Props/WestCrate/GrenadePracticeRack")
	for kind: int in 3:
		var offer := rack.get_child(kind) as Area3D
		var display := offer.get_node("GrenadeModel") as GrenadeModel
		_check(display.kind == kind and display.animator.current_animation == &"Idle"
			and display.animator.has_animation(&"PullPin") and display.animator.has_animation(&"Release"),
			"The rack displays the imported %s with all three clips" % GrenadeModel.LABELS[kind])
		await _aim_at(player, offer.global_position + Vector3(0, -1.40, 1.0), offer.global_position)
		player._request_interaction()
	var frag := rack.get_child(0) as Area3D
	await _aim_at(player, frag.global_position + Vector3(0, -1.40, 1.0), frag.global_position)
	player._request_interaction()
	_check(player.grenade_stock == Vector3i(2, 1, 1) and player.pocket_cash == 0, "Practice rack replenishes all types for free")
	player.server_select_quick_slot(3)
	_check(player.selected_weapon_slot == player.QuickSlot.GRENADES and player.grenade_kind == GrenadeModel.Kind.FRAG, "4 selects the first stocked throwable")
	player.server_select_quick_slot(3)
	_check(player.grenade_kind == GrenadeModel.Kind.SMOKE, "Pressing 4 again cycles into smoke")
	player.server_select_quick_slot(3)
	_check(player.grenade_kind == GrenadeModel.Kind.FLASH, "Pressing 4 again cycles into flash")
	player.position = Vector3(0, 0.05, 7.5)
	player.camera.rotation = Vector3.ZERO
	await _frames(2)
	# Keep movement fixed while allowing the throw to inherit a running velocity.
	player.velocity = Vector3.RIGHT * 3.0
	player._handle_captured_fire_press()
	player._advance_grenade_throw(0.24)
	player._process(0.016)
	_check(player.grenade_throw_phase == player.GrenadeThrow.PULLING_PIN
		and player._held_grenade.animator.current_animation == &"PullPin"
		and player._held_grenade.pin.visible and player._grenade_pin_weight() > 0.95,
		"Left click starts the imported pin pull with the off hand on the ring")
	var view := player._pistol_hands._grenade as GrenadeModel
	_check(view.visible and view.animator.current_animation == &"PullPin"
		and is_equal_approx(view.scale.x, GrenadeModel.GAMEPLAY_SCALE)
		and is_equal_approx(player._held_grenade.scale.x, view.scale.x)
		and (view.find_child("GrenadeBody", true, false) as MeshInstance3D).layers == PlayerViewLayers.FIRST_PERSON
		and (player._held_grenade.find_child("GrenadeBody", true, false) as MeshInstance3D).layers == PlayerViewLayers.EXTERNAL_BODY,
		"First-person and external grips match the larger model and pin animation")
	var view_rig := player._pistol_hands._skeleton as Skeleton3D
	var release_wrist: Basis = player._grenade_release_pose().basis * view.wrist_pose(false).basis
	_check(release_wrist.x.dot(Vector3.UP) > 0.7, "The throwing hand rolls knuckles-up at release")
	await view_rig.skeleton_updated
	_check(_wrist_bend(view_rig, "Right") < 30.0 and _wrist_bend(view_rig, "Left") < 45.0,
		"Both first-person wrists follow their forearms while the off hand grips the ring")
	_check(not player._grenade_hand.has_node("pin_pull"), "The pin stays quiet while the hand reaches for it")
	player._advance_grenade_throw(GrenadeModel.PIN_CLEARS_TIME - 0.24 + 0.01)
	player._process(0.016)
	var pin_sound := player._grenade_hand.get_node_or_null("pin_pull") as AudioStreamPlayer3D
	_check(pin_sound != null and pin_sound.stream == GrenadeModel.PIN_PULL_SOUND and pin_sound.bus == &"SFX",
		"The pin plays a positional sound when it clears")
	player._process(0.016)
	_check(player._grenade_hand.find_children("*", "AudioStreamPlayer3D", false, false).size() == 1,
		"Sampling the same pin pose does not replay the sound")
	player._advance_grenade_throw(GrenadeModel.PIN_STOW_TIME - GrenadeModel.PIN_CLEARS_TIME - 0.015)
	player._process(0.016)
	_check(view.ring.visible and is_equal_approx(player._grenade_pin_weight(), 1.0),
		"The off hand stays on the visible ring until it is stowed")
	player._advance_grenade_throw(0.025)
	player._process(0.016)
	_check(not view.ring.visible and not view.pin.visible and player._grenade_pin_weight() < 1.0,
		"The pin and ring are stowed before the off hand leaves them")
	player._advance_grenade_throw(GrenadeModel.PIN_PULL_TIME)
	player._advance_grenade_throw(1.0)
	player._process(0.016)
	_check(player.grenade_throw_phase == player.GrenadeThrow.PRIMED and not player._held_grenade.pin.visible
		and player._held_grenade.lever.visible and player.grenade_stock.z == 1 and not room.has_node("Props/Grenade_1"),
		"Holding after the pin pull keeps the lever in hand and stock intact")
	var mouse_up := InputEventMouseButton.new()
	mouse_up.button_index = MOUSE_BUTTON_LEFT
	player._unhandled_input(mouse_up)
	player._advance_grenade_throw(0.28)
	_check(player.grenade_throw_phase == player.GrenadeThrow.WINDUP and player.grenade_stock.z == 1 and not room.has_node("Props/Grenade_1"), "Wind-up keeps the grenade in hand and stock intact")
	player._process(0.016)
	await view_rig.skeleton_updated
	_check(_wrist_bend(view_rig, "Right") < 45.0, "The throwing wrist stays aligned at the top of the wind-up")
	player._advance_grenade_throw(player.GRENADE_WINDUP - 0.27)
	var projectile := room.get_node_or_null("Props/Grenade_1") as GameGrenade
	_check(is_instance_valid(projectile) and player.grenade_stock == Vector3i(2, 1, 0) and player.grenade_throw_phase == player.GrenadeThrow.FOLLOW_THROUGH, "Release consumes one grenade and starts the follow-through")
	if projectile != null:
		_check(projectile._model.kind == GrenadeModel.Kind.FLASH and projectile._model.animator.current_animation == &"Release"
			and not projectile._model.pin.visible, "The imported flashbang leaves the palm and plays its release clip")
		var origin := projectile.global_position
		var hand_release: Vector3 = player.camera.to_global(player._grenade_release_pose().origin)
		_check(origin.distance_to(hand_release) < 0.015 and projectile.linear_velocity.x > 2.0,
			"Grenade launches at the visible release point and inherits sideways player motion")
		_check(projectile.linear_velocity.dot(-player.camera.global_basis.z) > 14.5 and projectile.linear_velocity.y > 2.7,
			"The longer throw has forward speed and enough lift to arc")
		_check(is_equal_approx(projectile._model.scale.x, GrenadeModel.GAMEPLAY_SCALE),
			"The airborne grenade keeps its in-hand scale")
		_check(player in projectile.get_collision_exceptions(), "The released grenade initially clears the thrower")
		await _frames(8)
		_check(not projectile._model.lever.visible and room.has_node("Props/GrenadeLever_1"), "The released lever separates into a loose physics body")
		var lever_sound := room.get_node_or_null("Props/GrenadeLever_1/lever_release") as AudioStreamPlayer3D
		_check(lever_sound != null and lever_sound.stream == GrenadeModel.LEVER_RELEASE_SOUND,
			"The detached lever plays its own positional snap")
		await _frames(4)
		_check((projectile.global_position - origin).dot(-player.camera.global_basis.z) > 2.7,
			"The released grenade travels farther along its physical arc")
		_check(player not in projectile.get_collision_exceptions(), "Thrower collision returns after release clearance")
	player._advance_grenade_throw(player.GRENADE_FOLLOW_THROUGH + 0.01)
	_check(player.grenade_throw_phase == player.GrenadeThrow.IDLE, "The follow-through returns to ready")
	_check(room.restart_round(), "Round restart is available during the fuse")
	await _frames(3)
	_check(player.grenade_count() == 0 and not is_instance_valid(projectile), "Restart clears stock and pending grenades")


func _wrist_bend(rig: Skeleton3D, side: String) -> float:
	var lower := rig.get_bone_global_pose(rig.find_bone(side + "LowerArm"))
	var hand := rig.get_bone_global_pose(rig.find_bone(side + "Hand"))
	var forearm := hand.origin - lower.origin
	return rad_to_deg(forearm.angle_to(hand.basis.y))


func _physical_flight() -> void:
	var world := Node3D.new()
	var previous := current_scene
	root.add_child(world)
	current_scene = world
	previous.free()
	var floor := StaticBody3D.new()
	floor.position.y = -0.15
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(16, 0.3, 16)
	shape.shape = box
	floor.add_child(shape)
	world.add_child(floor)
	_add_wall(world, Vector3(1.9, 0.85, -2))
	_add_wall(world, Vector3(1.9, 0.85, 4.4))
	var frag := GameGrenade.spawn(world, 1, GrenadeModel.Kind.FRAG, Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0)), Vector3(2, 0, 0))
	var smoke := GameGrenade.spawn(world, 2, GrenadeModel.Kind.SMOKE, Transform3D(Basis(Vector3.FORWARD, 0.6), Vector3(0, 1.2, 2)), Vector3(2, 0, 0))
	var flash := GameGrenade.spawn(world, 3, GrenadeModel.Kind.FLASH, Transform3D(Basis.IDENTITY, Vector3(0, 1.2, -2)), Vector3(15, 0, 0))
	var glance := GameGrenade.spawn(world, 4, GrenadeModel.Kind.FRAG, Transform3D(Basis.IDENTITY, Vector3(1.57, 1.0, 3.9)), Vector3(3, 0, 11))
	_check(frag.get_child(0).shape is CapsuleShape3D and smoke.get_child(0).shape is CylinderShape3D, "The rounded frag shell and canister have different profiles")
	await _frames(12)
	_check(frag.linear_velocity.y < -1.0 and smoke.angular_velocity.length() > 1.0, "Gravity pulls the projectiles down while the canister tumbles")
	_check(flash.global_position.x < 1.83 and flash.linear_velocity.x <= 0.0, "The fast canister ricochets off a thin wall")
	_check(glance.global_position.x < 1.84 and absf(glance.linear_velocity.z) < 7.1,
		"A glancing impact loses sideways speed before the grenade skates away")
	var bounced := false
	for frame: int in 75:
		await physics_frame
		bounced = bounced or frag.linear_velocity.y > 0.12
	_check(bounced and frag.global_position.y < 0.12 and smoke.global_position.y < 0.14, "The frag bounces and the canister settles against the floor")
	await _frames(26)
	_check(not is_instance_valid(frag) and smoke.has_node("CanisterVapor") and flash.has_node("CanisterVapor"),
		"Smoke and flash leave spent canisters venting after the frag disappears")


func _effects() -> void:
	var world := Node3D.new()
	var previous := current_scene
	root.add_child(world)
	current_scene = world
	previous.free()
	var player := (load("res://scenes/player/test_player.tscn") as PackedScene).instantiate() as CharacterBody3D
	world.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	var officer := _add_officer(world, Vector3(0, 0, -3.0))
	var protected_actor := _add_officer(world, Vector3(2.5, 0, 0))
	var distant_actor := _add_officer(world, Vector3(-7.5, 0, 0))
	_add_wall(world, Vector3(1.0, 0.85, 0))
	var loose := (load("res://scenes/objects/brilliant.tscn") as PackedScene).instantiate() as CarryableLoot
	loose.position = Vector3(-1.6, 0.35, 0.9)
	world.add_child(loose)
	await _frames(3)
	var center := Vector3.UP * 0.20
	_burst(world, GrenadeModel.Kind.FRAG, center)
	var fireball := world.find_child("Fireball", true, false) as CPUParticles3D
	_check(fireball != null and (fireball.mesh as QuadMesh).size.x > 2.0 and fireball.initial_velocity_max > 5.0,
		"The frag has a larger, faster-expanding fireball")
	_check(player._is_dead and player._health == 0, "Frag deals 100 HP at the player's feet")
	_check(officer.get_health() > 0 and officer.get_health() < 100, "Frag deals partial damage farther away")
	_check(distant_actor.get_health() > 90.0 and distant_actor.get_health() < 100.0 and GameGrenade.frag_damage(8.1) == 0.0,
		"The larger blast reaches 7.5 m with falloff and ends at 8 m")
	_check(is_equal_approx(protected_actor.get_health(), 100), "A solid wall shields an NPC from blast damage")
	await _frames(2)
	_check(loose.linear_velocity.x < -1.0, "Frag knocks loose physics props away from its center")
	player.restart_for_round(Transform3D.IDENTITY)
	player.position = Vector3(0, 0, 4.0)
	player.camera.look_at(Vector3(0, 1.3, 2.2))
	await _frames(2)
	_burst(world, GrenadeModel.Kind.FLASH, Vector3(0, 1.3, 2.2))
	var overlay: ColorRect = player._grenade_screen._flash
	_check(overlay.color == Color.WHITE and overlay.get_parent().layer > 5, "A direct nearby flash covers the whole game HUD with opaque white")
	await _frames(55)
	player._grenade_screen.show_flash(0.2)
	_check(overlay.color == Color.WHITE, "Whiteout lasts through the first second and a weaker flash cannot shorten it")
	await _frames(60)
	_check(overlay.color.a > 0.0 and overlay.color.a < 1.0, "Whiteout fades after the hold")
	await _frames(105)
	_check(overlay.color.a < 0.01, "The direct flash clears after recovery")
	player._grenade_screen.clear()
	player.position = Vector3(5.0, 0, 0.6)
	player.camera.look_at(player.camera.global_position + Vector3.RIGHT)
	await _frames(2)
	var flash_origin := Vector3(0, 0.12, 0)
	var cover_ray := PhysicsRayQueryParameters3D.create(flash_origin, player.camera.global_position, 1)
	_check(not world.get_world_3d().direct_space_state.intersect_ray(cover_ray).is_empty(), "A wall stands between the viewer and the flash")
	_burst(world, GrenadeModel.Kind.FLASH, flash_origin)
	_check(overlay.color == Color.WHITE, "The screen whites out five meters from a floor-level flash through the wall while looking away")
	_check(officer.is_flash_blind() and protected_actor.is_flash_blind(), "NPCs in range are blinded on both sides of the wall")
	await _frames(235)
	_check(not officer.is_flash_blind() and player._grenade_screen._flash.color.a < 0.01, "Player and NPC vision recover")
	var hitboxes := player.get_node("DamageHitboxes")
	hitboxes.remove_from_group("humanoid_hit_surfaces")
	player.position = Vector3(11, 0, 0)
	await _frames(2)
	_burst(world, GrenadeModel.Kind.FLASH, flash_origin)
	_check(overlay.color == Color.WHITE, "Flash reaches eleven meters even when the player hitboxes are not registered")
	hitboxes.add_to_group("humanoid_hit_surfaces")
	player._grenade_screen.clear()
	player.position = Vector3(14.2, 0, 0)
	await _frames(2)
	_burst(world, GrenadeModel.Kind.FLASH, flash_origin)
	_check(overlay.color.a == 0.0, "A player beyond the flash radius keeps clear vision")
	_burst(world, GrenadeModel.Kind.SMOKE, Vector3.ZERO)
	await _frames(85)
	_check(GrenadeBurst.blocks_sight(player, Vector3(0, 1.1, -7), Vector3(0, 1.1, 7)), "Smoke blocks a sight line even when both actors are outside")
	_check(not GrenadeBurst.blocks_sight(player, Vector3(6, 1.1, -7), Vector3(6, 1.1, 7)), "Smoke does not block a clear line around the cloud")
	_check(GrenadeBurst.density_at(player, Vector3(0, 1.1, 0)) > 0.9, "Inside the cloud the player has dense obstruction")
	await _frames(14 * 60 - 85)
	var cloud := get_first_node_in_group("grenade_smoke") as GrenadeBurst
	_check(cloud != null and (cloud.get_node("Cloud") as CPUParticles3D).emitting
		and GrenadeBurst.density_at(player, Vector3(0, 1.1, 0)) > 0.9
		and GrenadeBurst.blocks_sight(player, Vector3(0, 1.1, -7), Vector3(0, 1.1, 7)),
		"Smoke still emits and obscures vision after 14 seconds")
	await _frames(6 * 60)
	_check(not is_instance_valid(cloud) and not GrenadeBurst.blocks_sight(player, Vector3(0, 1.1, -7), Vector3(0, 1.1, 7)),
		"Smoke fades, clears sight and frees the cloud by 20 seconds")
	var pane := (load("res://scenes/objects/auirel_breakable_window.tscn") as PackedScene).instantiate() as AuirelBreakableWindow
	pane.position = Vector3(8.5, 1.4, -4.0)
	world.add_child(pane)
	await _frames(2)
	var blast_point := pane.global_position + Vector3.BACK * 5.0
	_burst(world, GrenadeModel.Kind.FLASH, blast_point)
	_check(not pane.broken, "Flash leaves glass intact at 5 m")
	_burst(world, GrenadeModel.Kind.FRAG, blast_point)
	_check(not pane.broken, "Frag leaves the pane intact five meters from the blast")
	_burst(world, GrenadeModel.Kind.FRAG, pane.global_position + Vector3.BACK * 2.0)
	_check(pane.broken, "Frag still shatters nearby glass")
	var doors := (load("res://scenes/objects/auirel_front_doors.tscn") as PackedScene).instantiate() as Node3D
	doors.position = Vector3(12, 0, 0)
	world.add_child(doors)
	await _frames(2)
	_burst(world, GrenadeModel.Kind.FLASH, doors.global_position + Vector3(0, 1.4, 1.0))
	_check(doors.get_node("LeftHinge").glass_broken and doors.get_node("RightHinge").glass_broken, "Flash shatters both door panes in range")


func _shop_and_glass() -> void:
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	var level := current_scene as Node3D
	var player := level.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	player.set_process(false)
	var dealer := level.get_node("ArmsDealer") as ArmsDealerAnimation
	var dealer_body := dealer.get_node("CollisionBody") as ArmsDealerSales
	var shop := level.get_node("DealerShop") as DealerShop
	var coat := dealer.find_child("CH_Coat", true, false) as MeshInstance3D
	var rig := dealer.find_child("Skeleton3D", true, false) as Skeleton3D
	_check(coat.mesh.get_surface_count() == ArmsDealerAnimation.COAT_SURFACES.size()
		and rig.get_node("CoatStockL").get_child_count() == 6 and rig.get_node("CoatStockR").get_child_count() == 6
		and not dealer.find_child("CH_PropGrenade", true, false).visible, "The imported stock fills both coat panels without the old prop meshes")
	_check(player.pocket_cash == 1000, "New Auirel session gives $1,000 in pocket cash")
	_check(not level.has_node("GrenadeStall"), "Auirel uses the dealer instead of a grenade stall")
	var approach_point := dealer.global_position + Vector3.BACK * 1.6
	var dealer_chest := dealer.global_position + Vector3.UP * 1.2
	await _aim_at(player, approach_point, dealer_chest)
	_check(player.interaction_ray.get_collider() == dealer_body, "The ordinary interaction ray reaches the Arms Dealer")
	player._request_interaction()
	_check(shop.visible and dealer._clip_name() == "CoatFlash" and shop._offers.size() == 5, "E shows all five offers and the dealer opens his coat")
	player.pocket_cash = 0
	await process_frame
	shop._buy.pressed.emit()
	_check(shop._buy.disabled and not dealer_body.shop_purchase_pending() and player.grenade_count() == 0, "The menu blocks an unfunded purchase")
	player.pocket_cash = 150
	await process_frame
	shop._buy.pressed.emit()
	await _aim_at(player, approach_point + Vector3.BACK * 3.5, dealer_chest)
	_check(not shop.visible and not dealer_body.shop_purchase_pending() and player.pocket_cash == 150 and player.grenade_count() == 0,
		"Leaving reach cancels the handoff without a charge")
	await _aim_at(player, approach_point, dealer_chest)
	player._request_interaction()
	for kind: int in 3:
		(shop._list.get_child(kind) as Button).pressed.emit()
		await process_frame
		shop._buy.pressed.emit()
		shop._buy.pressed.emit()
		_check(dealer_body.shop_purchase_pending() and player.grenade_count() == kind and player.pocket_cash == 150 - kind * 50,
			"The selected grenade is queued without charging early or duplicating the order")
		var shown_in_hand := false
		var offered_in_hand := false
		for frame: int in 420:
			await physics_frame
			if dealer._handoff_mount != null:
				var offered := dealer._handoff_mount.get_child(0) as GrenadeModel
				shown_in_hand = shown_in_hand or (dealer._clip_name() == "ShowPiece" and offered.kind == kind)
				offered_in_hand = offered_in_hand or (dealer._clip_name() == "HandOver" and offered.kind == kind)
			if not dealer_body.shop_purchase_pending():
				break
		_check(shown_in_hand and offered_in_hand, "Dealer shows %s on his palm before handing it over" % GrenadeModel.LABELS[kind])
		_check(player.grenade_stock[kind] == 1 and player.pocket_cash == 150 - (kind + 1) * 50,
			"Taking the offered %s grants one item and charges $50" % GrenadeModel.LABELS[kind])
		await _frames(87)
	_check(player.grenade_stock == Vector3i(1, 1, 1) and player.pocket_cash == 0,
		"The dealer sells all three grenade types for $50 each")
	player.pocket_cash = 1000
	(shop._list.get_child(ArmsDealerSales.Item.RIFLE) as Button).pressed.emit()
	await _frames(190)
	_check(dealer.case_is_open() and dealer._case_stock.size() == 2 and dealer._case_stock[0].visible and dealer._case_stock[1].visible,
		"Selecting a firearm opens the guitar case with both models inside")
	await _start_firearm_handoff(shop, dealer, player, PistolWeapon.Kind.AR15)
	await _aim_at(player, approach_point + Vector3.BACK * 3.5, dealer_chest)
	_check(not dealer_body.shop_purchase_pending() and player.pocket_cash == 1000 and not player.owns_weapon(PistolWeapon.Kind.AR15)
		and dealer._case_stock[1].visible and dealer._case_stock[1].get_parent() == dealer._case_mount,
		"Leaving during a firearm handoff returns the display model to the case and preserves cash")
	await _aim_at(player, approach_point, dealer_chest)
	player._request_interaction()
	(shop._list.get_child(ArmsDealerSales.Item.RIFLE) as Button).pressed.emit()
	await _start_firearm_handoff(shop, dealer, player, PistolWeapon.Kind.AR15)
	await _frames(55)
	_check(player.pocket_cash == 0 and player._pistol is AR15Weapon and not dealer._case_stock[1].visible,
		"Buying the AR-15 costs $1,000, equips it, and removes the display rifle")
	player.pocket_cash = 500
	(shop._list.get_child(ArmsDealerSales.Item.PISTOL) as Button).pressed.emit()
	await _start_firearm_handoff(shop, dealer, player, PistolWeapon.Kind.PISTOL)
	await _frames(55)
	_check(player.pocket_cash == 0 and player.owns_weapon(PistolWeapon.Kind.PISTOL) and player.selected_weapon_slot == 2
		and shop._buy.disabled and not dealer._case_stock[0].visible,
		"Buying the pistol costs $500 and blocks duplicate purchases")
	shop.close_shop()
	_check(not player._interaction_menu_open and dealer._clip_name() == "PackUp", "Closing the menu gives back player control and packs up the case")
	var left := level.get_node("FrontDoors/LeftHinge") as AuirelFrontDoorLeaf
	var right := level.get_node("FrontDoors/RightHinge") as AuirelFrontDoorLeaf
	var doorway := (level.get_node("FrontDoors") as Node3D).global_position
	var near_panes: Array[Node] = [
		level.get_node("StorefrontWindows/WestInner"), level.get_node("StorefrontWindows/WestSidelight"),
		level.get_node("StorefrontWindows/EastSidelight"), level.get_node("StorefrontWindows/EastInner"),
	]
	_burst(level, GrenadeModel.Kind.SMOKE, doorway + Vector3(0, 0.75, 0.6))
	_check(not left.glass_broken and not near_panes[0].broken, "Smoke leaves door and window glass intact")
	# A flying grenade can bounce away from the entrance. Keep a fresh copy
	# of the storefront for assertions tied to a fixed detonation point.
	var control := Node3D.new()
	level.add_child(control)
	control.position.x = 100.0
	var control_doors := level.get_node("FrontDoors").duplicate() as Node3D
	var control_windows := level.get_node("StorefrontWindows").duplicate() as Node3D
	control.add_child(control_doors)
	control.add_child(control_windows)

	await _aim_at(player, doorway + Vector3(0.0, 0.02, 2.8), doorway + Vector3(0.0, 1.1, 0.0))
	player.server_select_quick_slot(3)
	player._advance_weapon_switch(0.30)
	player._handle_captured_fire_press()
	player._request_throw(true)
	player._advance_grenade_throw(GrenadeModel.PIN_PULL_TIME + 0.01)
	player._advance_grenade_throw(player.GRENADE_WINDUP + 0.01)
	var thrown := level.get_node_or_null("Grenade_1") as GameGrenade
	_check(is_instance_valid(thrown), "The normal throw path launches a frag toward the Auirel doors")
	for frame: int in 130:
		if not is_instance_valid(thrown):
			break
		await physics_frame
	_check(not is_instance_valid(thrown), "The thrown frag detonates on the normal fuse")
	var control_left := control_doors.get_node("LeftHinge") as AuirelFrontDoorLeaf
	var control_right := control_doors.get_node("RightHinge") as AuirelFrontDoorLeaf
	_burst(level, GrenadeModel.Kind.FRAG, control_doors.global_position + Vector3(0.0, 0.8, 0.55))
	_check(control_left.glass_broken and control_right.glass_broken, "A frag at the entrance shatters both nearby door leaves")
	_check(control_windows.get_node("WestSidelight").broken and control_windows.get_node("EastSidelight").broken,
		"A doorway blast shatters the adjacent sidelights")
	_check(not control_windows.get_node("WestInner").broken and not control_windows.get_node("EastInner").broken
		and not control_windows.get_node("WestOuter").broken,
		"A doorway blast leaves the windows farther down the storefront intact")
	await _frames(2)
	_check(control_left.get_glass_collision().disabled and control_right.get_glass_collision().disabled
		and not control_left.get_node("LatchStileCollision").disabled and not control_right.get_node("LatchStileCollision").disabled,
		"Both door panes lose collision while their frames remain solid")
	control.queue_free()

	var display: AuirelDisplayCase
	for pane_node: Node in get_nodes_in_group("blast_glass"):
		if pane_node is AuirelDisplayCase and not pane_node.broken:
			display = pane_node
			break
	_check(display != null, "Displays deeper inside the showroom remain intact")
	if display != null:
		var showcase_glass := display.get_glass_collision()
		var top := (showcase_glass.shape as BoxShape3D).size.y * 0.5
		_burst(level, GrenadeModel.Kind.FRAG, showcase_glass.to_global(Vector3.UP * (top + 0.16)))
		_check(display.broken and display.has_node("JewelryPickup"), "Frag breaks display glazing and exposes jewelry")
	var mirror := level.get_node("RestroomMirror") as MeshInstance3D
	_check(not mirror.broken, "The distant mirror survives the storefront blast")
	_burst(level, GrenadeModel.Kind.FRAG, mirror.to_global(Vector3.BACK))
	_check(mirror.broken and not mirror.visible and mirror.get_node("Reflection").render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"A nearby blast shatters the restroom mirror and stops its reflection")


func _start_firearm_handoff(shop: DealerShop, dealer: ArmsDealerAnimation, player: CharacterBody3D, kind: PistolWeapon.Kind) -> void:
	for frame: int in 320:
		if dealer.case_is_open():
			break
		await physics_frame
	var gun := dealer._case_stock[kind]
	var case_origin := dealer._case_mount.global_position
	var stock_position := gun.global_position
	var cash: int = player.pocket_cash
	var pickup_distance := INF
	shop._buy.pressed.emit()
	shop._buy.pressed.emit()
	for frame: int in 110:
		await physics_frame
		if pickup_distance == INF and gun.get_parent() == dealer._firearm_hand:
			pickup_distance = gun.global_position.distance_to(stock_position)
		if dealer.firearm_handoff_time() >= 1.4:
			break
	_check(pickup_distance < 0.04, "The dealer's hand meets the firearm in the case before lifting it")
	_check(gun.visible and gun.get_parent() == dealer._firearm_hand and gun.global_position.y > stock_position.y + 0.5
		and dealer._case_mount.global_position.distance_to(case_origin) < 0.025,
		"The dealer lifts the selected firearm and presents it while the open case stays on the ground")
	_check(player.pocket_cash == cash and not player.owns_weapon(kind) and shop._buy.disabled,
		"The firearm sale remains pending until the dealer lets go")


func _aim_at(player: CharacterBody3D, position: Vector3, target: Vector3) -> void:
	player.position = position
	player.camera.look_at(target)
	await _frames(2)


func _add_officer(parent: Node3D, at: Vector3) -> Node3D:
	var officer := (load("res://scenes/characters/officer.tscn") as PackedScene).instantiate() as Node3D
	officer.patrol_enabled = false
	officer.position = at
	parent.add_child(officer)
	return officer


func _add_wall(world: Node3D, at: Vector3) -> void:
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.14, 3.8, 3.3)
	collision.shape = box
	wall.add_child(collision)
	wall.position = at
	world.add_child(wall)


func _burst(level: Node3D, kind: int, at: Vector3) -> void:
	_serial += 1
	GameGrenade.spawn(level, _serial, kind, Transform3D(Basis.IDENTITY, at), Vector3.ZERO).detonate()


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
