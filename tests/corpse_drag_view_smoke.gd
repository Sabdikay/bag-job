extends SceneTree
## Headless regression test for first-person sleeve and hand visibility while dragging corpses
## and performing other body-arm actions across steep look-down pitches and crouches.

const Settings := preload("res://scripts/game_settings.gd")
const ViewLayers := preload("res://scripts/presentation/player_view_layers.gd")
const PLAYER := preload("res://scenes/player/test_player.tscn")
const OFFICER := preload("res://scenes/characters/officer.tscn")
const PISTOL := preload("res://scenes/objects/pistol_weapon.tscn")

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var settings := root.get_node("GameSettings") as Settings
	var original_avatar: int = settings.player_avatar

	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	_add_floor(world)

	for avatar: int in [Settings.Avatar.COOL_GUY, Settings.Avatar.HEIST_ROBBER]:
		settings.player_avatar = avatar
		await _test_avatar(world, avatar == Settings.Avatar.HEIST_ROBBER)

	settings.player_avatar = original_avatar
	world.queue_free()
	await _frames(2)
	print("Corpse drag view smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_avatar(world: Node3D, is_robber: bool) -> void:
	var tag := "HeistRobber" if is_robber else "CoolGuy"
	var top_name := "CH_TrackTop" if is_robber else "CH_Sweater"
	var pants_name := "CH_TrackPants" if is_robber else "CH_Jeans"

	var player := PLAYER.instantiate() as CharacterBody3D
	world.add_child(player)
	player.set_physics_process(false)

	var npc := OFFICER.instantiate() as Node3D
	npc.patrol_enabled = false
	npc.position = Vector3(0.0, 0.0, -1.2)
	world.add_child(npc)
	await _phys_frames(2)

	npc.apply_weapon_damage(1000.0, "head")
	await _phys_frames(110)

	var body := player._body_model as Node3D
	var top := body.find_child(top_name, true, false) as MeshInstance3D
	var pants := body.find_child(pants_name, true, false) as MeshInstance3D
	var hands := body.find_child("CH_Hands", true, false) as MeshInstance3D
	var torso := player._first_person_torso as FirstPersonTorso
	var sleeves := top.get_node_or_null("FirstPersonSleeves") as FirstPersonSleeves

	_check(top != null and pants != null and hands != null and torso != null and sleeves != null,
		"%s initializes first-person torso, sleeves, and body hands" % tag)
	if top == null or pants == null or hands == null or torso == null or sleeves == null:
		player.queue_free()
		npc.queue_free()
		await _frames(3)
		return

	_check(sleeves.layers == ViewLayers.FIRST_PERSON
		and sleeves.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		and sleeves.skin == top.skin
		and sleeves.mesh != null and sleeves.mesh.get_surface_count() > 0,
		"%s sleeve mesh binds to body skin on FIRST_PERSON without shadows" % tag)
	if is_robber:
		var track_arrays := sleeves.mesh.surface_get_arrays(0)
		_check(sleeves.mesh.get_surface_count() == 2
			and track_arrays[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array,
			"%s keeps two striped sleeve surfaces with CUSTOM0 rest coordinates" % tag)
	else:
		var top_indices := top.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array
		var sleeve_indices := sleeves.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array
		_check(sleeve_indices.size() > 0 and sleeve_indices.size() < top_indices.size(),
			"%s sleeve mesh filters sweater triangles to arms only" % tag)

	# Equip weapon first to verify grabbing a corpse stows weapon viewmodel and restores body hands cleanly.
	var pistol := PISTOL.instantiate() as PistolWeapon
	world.add_child(pistol)
	player.equip_pistol(pistol)
	await _frames(4)
	_check(player._pistol_hands.visible and not sleeves.visible
		and (hands.layers & player.camera.cull_mask) == 0,
		"%s hides first-person sleeves and body hands while aiming pistol" % tag)
	var weapon_hands := player._pistol_hands as PistolHands
	var arm_mesh := weapon_hands._sleeve_bend
	_check(_has_closed_sleeves(arm_mesh.pistol_sleeves) and _has_closed_sleeves(arm_mesh.rifle_sleeves),
		"%s weapon sleeves have closed shoulders and cuffs" % tag)

	var ragdoll := npc.get_node("Ragdoll") as HumanoidRagdoll
	var chest := ragdoll._chest
	player.global_position = Vector3(chest.global_position.x, 0.0, chest.global_position.z + 0.8)
	player.look_at(Vector3(chest.global_position.x, 0.0, chest.global_position.z), Vector3.UP)
	player._look_yaw = player.rotation.y
	player.camera.look_at(chest.global_position)
	player._look_pitch = player.camera.rotation.x
	var ray := player.camera.get_node("InteractionRay") as RayCast3D
	ray.force_raycast_update()
	var hit := ray.get_collider()
	player.server_interact(hit if hit != null else chest)
	await _phys_frames(45)
	_check(is_instance_valid(player._dragged_corpse) and not player._pistol_hands.visible,
		"%s enters corpse drag and holsters weapon viewmodel" % tag)

	# Verify standing drag at normal pitch and steep downward pitches.
	for pitch_deg: float in [-25.0, -58.0, -75.0, -85.0]:
		player._look_pitch = deg_to_rad(pitch_deg)
		player._apply_camera_pose(player._look_pitch)
		player._update_first_person_body_view()
		var expect_culled := is_robber or pitch_deg < -57.9
		_assert_drag_visibility(player, top, pants, hands, torso, sleeves, expect_culled,
			"%s standing drag at %.0f deg" % [tag, pitch_deg])

	# Verify crouched drag across all pitches.
	player._set_crouching(true)
	await _phys_frames(25)
	for pitch_deg: float in [-25.0, -55.0, -75.0, -85.0]:
		player._look_pitch = deg_to_rad(pitch_deg)
		player._apply_camera_pose(player._look_pitch)
		player._update_first_person_body_view()
		var expect_culled := is_robber or pitch_deg < -40.1
		_assert_drag_visibility(player, top, pants, hands, torso, sleeves, expect_culled,
			"%s crouched drag at %.0f deg" % [tag, pitch_deg])

	# Release corpse and verify unarmed crouch & sprint do NOT leak sleeves or body hands.
	player._dragged_corpse.stop_drag()
	player.unequip_pistol(pistol)
	pistol.queue_free()
	player._look_pitch = deg_to_rad(-75.0)
	player._apply_camera_pose(player._look_pitch)
	player._update_first_person_body_view()
	_check((top.layers & player.camera.cull_mask) == 0
		and torso.visible
		and not sleeves.visible
		and (hands.layers & player.camera.cull_mask) == 0
		and (hands.layers & ViewLayers.FIRST_PERSON) == 0,
		"%s unarmed crouch does not show first-person sleeves or body hands" % tag)

	player._set_crouching(false)
	await _phys_frames(20)
	player._look_pitch = 0.0
	player._apply_camera_pose(0.0)
	player.locomotion_animation = &"Run_loop"
	player._update_first_person_body_view()
	_check((top.layers & player.camera.cull_mask) == 0
		and torso.visible
		and not sleeves.visible
		and (hands.layers & player.camera.cull_mask) == 0,
		"%s unarmed sprint hides sleeves and body hands" % tag)
	player.locomotion_animation = &"Idle_loop"

	# Other body-arm carries stay visible when crouched/steep, and standing uses full upper body.
	player._on_carry_state_changed(true)
	player._look_pitch = deg_to_rad(-75.0)
	player._apply_camera_pose(player._look_pitch)
	player._update_first_person_body_view()
	_assert_drag_visibility(player, top, pants, hands, torso, sleeves, false,
		"%s standing look-down while carrying loot" % tag)
	player._set_crouching(true)
	await _phys_frames(20)
	player._look_pitch = deg_to_rad(-55.0)
	player._apply_camera_pose(player._look_pitch)
	player._update_first_person_body_view()
	_assert_drag_visibility(player, top, pants, hands, torso, sleeves, true,
		"%s crouched look-down while carrying loot" % tag)
	player._on_carry_state_changed(false)

	player._safe_carrying = true
	player._update_first_person_body_view()
	_assert_drag_visibility(player, top, pants, hands, torso, sleeves, true,
		"%s crouched look-down while carrying safe" % tag)
	player._safe_carrying = false

	player._cash_reach_time = 0.25
	player._update_first_person_body_view()
	_assert_drag_visibility(player, top, pants, hands, torso, sleeves, true,
		"%s crouched look-down while reaching for cash" % tag)
	player._cash_reach_time = 0.0
	player._update_first_person_body_view()
	_check(not sleeves.visible and (hands.layers & ViewLayers.FIRST_PERSON) == 0,
		"%s clears sleeve and FIRST_PERSON hand bit when carry ends" % tag)
	player._set_crouching(false)
	await _phys_frames(15)

	# Remote observer representation never renders first-person sleeves.
	player.server_interact(chest)
	await _phys_frames(15)
	player._is_local_player = false
	player._update_body_view_layers()
	_check(not sleeves.visible and hands.layers == 1 and top.layers == 1,
		"%s hides first-person sleeves and resets body layers for remote peers" % tag)
	if is_instance_valid(player._dragged_corpse):
		player._dragged_corpse.stop_drag()

	player.queue_free()
	npc.queue_free()
	await _frames(4)


func _assert_drag_visibility(
	player: CharacterBody3D,
	top: MeshInstance3D,
	pants: MeshInstance3D,
	hands: MeshInstance3D,
	torso: FirstPersonTorso,
	sleeves: FirstPersonSleeves,
	expect_culled: bool,
	label: String
) -> void:
	var cull: int = player.camera.cull_mask
	var top_visible: bool = (top.layers & cull) != 0
	var pants_visible: bool = (pants.layers & cull) != 0
	var hands_visible: bool = (hands.layers & cull) != 0
	var external_ok: bool = (top.layers & ViewLayers.EXTERNAL_BODY) != 0 \
		and (hands.layers & ViewLayers.EXTERNAL_BODY) != 0 \
		and (sleeves.layers & ViewLayers.EXTERNAL_BODY) == 0
	if expect_culled:
		_check(not top_visible and torso.visible and pants_visible
			and sleeves.visible and (sleeves.layers & cull) != 0
			and hands_visible and (hands.layers & ViewLayers.FIRST_PERSON) != 0
			and external_ok,
			"%s shows tucked sleeves, body hands, torso, and mirrors cleanly" % label)
	else:
		_check(top_visible and not torso.visible and pants_visible
			and not sleeves.visible and hands_visible
			and (hands.layers & ViewLayers.FIRST_PERSON) == 0
			and external_ok,
			"%s uses regular upper body and hands when collar does not clip" % label)


func _add_floor(world: Node3D) -> void:
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(20.0, 0.2, 20.0)
	col.shape = shape
	floor_body.position.y = -0.1
	floor_body.add_child(col)
	world.add_child(floor_body)


func _phys_frames(count: int) -> void:
	for _i: int in count:
		await physics_frame


func _has_closed_sleeves(mesh: Mesh) -> bool:
	var vertex_ids: Dictionary[Vector3, int] = {}
	var edges: Dictionary[Vector2i, int] = {}
	var weld_step := Vector3.ONE * 0.00001
	for surface: int in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var welded := PackedInt32Array()
		for vertex: Vector3 in vertices:
			var position := vertex.snapped(weld_step)
			if not vertex_ids.has(position):
				vertex_ids[position] = vertex_ids.size()
			welded.append(vertex_ids[position])
		for first: int in range(0, indices.size(), 3):
			for corner: int in 3:
				var a := welded[indices[first + corner]]
				var b := welded[indices[first + (corner + 1) % 3]]
				var edge := Vector2i(mini(a, b), maxi(a, b))
				edges[edge] = edges.get(edge, 0) + 1
	return not edges.is_empty() and edges.values().all(func(count: int) -> bool: return count == 2)


func _frames(count: int) -> void:
	for _i: int in count:
		await process_frame


func _check(passed: bool, message: String) -> void:
	print(("PASS: " if passed else "FAIL: ") + message)
	if not passed:
		_failures += 1
