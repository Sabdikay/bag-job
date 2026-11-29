extends SceneTree
## Godot --headless --fixed-fps 60 --path . --script res://tests/player_body_actions_smoke.gd

const PLAYER := preload("res://scenes/player/test_player.tscn")
const MAGAZINE_WEAPONS: Array[PackedScene] = [
	preload("res://scenes/objects/pistol_weapon.tscn"),
	preload("res://scenes/objects/ar15_weapon.tscn"),
]
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var settings := root.get_node("GameSettings")
	var original: int = settings.player_avatar
	for avatar: int in 2:
		settings.player_avatar = avatar
		var player := PLAYER.instantiate() as CharacterBody3D
		world.add_child(player)
		player.set_physics_process(false)
		await _frames(4)
		_check(int(player.avatar_kind) == avatar, "Loads avatar %d" % avatar)
		for scene: PackedScene in MAGAZINE_WEAPONS:
			await _check_magazine(player, scene.instantiate() as PistolWeapon)
		await _check_smoke_handoff(player)
		player.queue_free()
		await _frames(2)
	settings.player_avatar = original
	print("Player body actions smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_magazine(player: CharacterBody3D, weapon: PistolWeapon) -> void:
	player.equip_pistol(weapon)
	await _frames(3)
	var rifle := weapon is AR15Weapon
	var body: PistolBodyAim = player._body_ar15_aim if rifle else player._body_pistol_aim
	# Exercise the body pose used by an observer, where the aim state comes from the host.
	player._is_local_player = false
	player.robber_aiming = true
	await _frames(18)
	var attachment: BoneAttachment3D = player._body_ar15 if rifle else player._body_pistol
	var model := attachment.get_child(0) as Node3D
	var direction: Vector3 = player.pistol_mount.get_aim_direction(Vector2.ZERO)
	var label := "%s avatar %d" % [weapon.display_name, player.avatar_kind]
	_check(body.ads_weight > 0.95 and (-model.global_basis.z.normalized()).dot(direction) > 0.97,
		label + " points the raised body weapon along the aim")
	var seated := _magazine_position(body)
	if rifle:
		weapon.ammo = 3
	else:
		weapon.pistol.ammo = 3
	player.server_reload_weapon()
	var largest_travel := 0.0
	var observed_contact := false
	for frame: int in 90:
		await process_frame
		largest_travel = maxf(largest_travel, seated.distance_to(_magazine_position(body)))
		observed_contact = observed_contact or body._reload_weight() > 0.95
	_check(largest_travel > 0.05 and observed_contact, label + " removes its body magazine and grips it")
	_check(seated.distance_to(_magazine_position(body)) < 0.005 and body.reload_time < 0.0,
		label + " reseats its body magazine, then releases the reload pose")
	player.unequip_pistol(weapon)
	weapon.queue_free()
	player.robber_aiming = false
	player._is_local_player = true
	await _frames(2)


func _magazine_position(body: PistolBodyAim) -> Vector3:
	if body.rifle:
		return body._rifle_magazine.position
	return body._pistol_rig.get_bone_global_pose(body._magazine_bone).origin


func _check_smoke_handoff(player: CharacterBody3D) -> void:
	var visual: SmokingVisual = player._smoking_visual
	player._start_taunt(4, SmokingVisual.MOUTH)
	await _frames(16)
	_check(visual._hand_ik.influence > 0.95 and visual._mouth_weight > 0.1,
		"Avatar %d raises the cigar with an engaged hand" % player.avatar_kind)
	await _frames(26)
	_check(visual._hand_ik.influence < 0.01 and visual._mouth_weight > 0.99,
		"Avatar %d releases the cigar at the lips" % player.avatar_kind)
	player._start_taunt(4, SmokingVisual.HAND)
	await _frames(7)
	_check(visual._hand_ik.influence > 0.9 and visual._mouth_weight > 0.99,
		"Avatar %d reaches the lips before moving the cigar" % player.avatar_kind)
	await _frames(29)
	_check(visual._hand_ik.influence > 0.95 and visual._mouth_weight < 0.01 and visual._hand.is_visible_in_tree(),
		"Avatar %d carries the cigar in its hand" % player.avatar_kind)
	var rig: Skeleton3D = visual._skeleton
	var gaps: Array[float] = []
	var index := rig.find_bone(&"LeftIndexIntermediate")
	var middle := rig.find_bone(&"LeftMiddleIntermediate")
	var measure := func() -> void:
		var midpoint := rig.get_bone_global_pose(index).origin.lerp(rig.get_bone_global_pose(middle).origin, 0.5)
		var contact := visual._hand.to_local(rig.to_global(midpoint))
		var stem := Vector3.UP * clampf(contact.y, 0.0, visual._hand._length)
		gaps.append(contact.distance_to(stem))
	rig.skeleton_updated.connect(measure)
	await _frames(3)
	rig.skeleton_updated.disconnect(measure)
	_check(not gaps.is_empty() and gaps.max() < 0.008, "The cigar stays between the rendered fingers")
	var weapon := MAGAZINE_WEAPONS[0].instantiate() as PistolWeapon
	player.equip_pistol(weapon)
	await _frames(3)
	weapon.pistol.ammo = 3
	player.server_reload_weapon()
	await _frames(16)
	_check(player._smoke_state == SmokingVisual.MOUTH and not weapon.pistol.is_reloading()
		and visual._hand_ik.influence > 0.95, "Reload waits while the hand returns the cigar to the lips")
	await _frames(25)
	_check(weapon.pistol.is_reloading() and visual._hand_ik.influence < 0.01,
		"The support hand is free when the magazine starts moving")
	player.unequip_pistol(weapon)
	weapon.queue_free()


func _frames(count: int) -> void:
	for frame: int in count:
		await process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
