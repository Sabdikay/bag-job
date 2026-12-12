extends SceneTree
## Unified multi-character contract test across CoolGuy, HeistRobber, Dex, and Cole.
## Run: godot --headless --fixed-fps 60 --path . -s res://tests/avatar_contract_smoke.gd

const PLAYER := preload("res://scenes/player/test_player.tscn")
const Settings := preload("res://scripts/game_settings.gd")
const ViewLayers := preload("res://scripts/presentation/player_view_layers.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	floor_shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)
	root.add_child(world)
	current_scene = world

	var specs := PlayerAvatarCatalog.specs()
	_check(specs.size() == 4, "Avatar catalog registers all 4 playable characters")

	for spec: PlayerAvatarCatalog.AvatarSpec in specs:
		await _check_avatar(world, spec)

	world.queue_free()
	await _frames(2)
	print("Avatar contract smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_avatar(world: Node3D, spec: PlayerAvatarCatalog.AvatarSpec) -> void:
	var player := PLAYER.instantiate() as CharacterBody3D
	world.add_child(player)
	player.avatar_kind = spec.id
	await _frames(4)
	player.set_physics_process(false)

	var tag := spec.node_name
	var visual := player._avatar as PlayerAvatarVisual
	var cam: Camera3D = player.camera
	_check(visual != null and is_instance_valid(visual.skeleton) and is_instance_valid(visual.garment)
		and is_instance_valid(visual.hands_mesh),
		"%s exposes unified PlayerAvatarVisual contract (skeleton, garment, hands)" % tag)
	_check(visual.arm_scale > 0.85 and visual.arm_scale < 1.30 and visual.collar_top_y > 1.0,
		"%s calibrates rig proportions (arm_scale=%.2f collar_top=%.2f)" % [tag, visual.arm_scale, visual.collar_top_y])
	_check(player.get_node_or_null(spec.node_name) == visual,
		"%s preserves expected character root node name" % tag)

	# 1P head & external-only isolation check.
	for head_mesh: MeshInstance3D in visual.external_only_meshes:
		_check((head_mesh.layers & cam.cull_mask) == 0 and (head_mesh.layers & ViewLayers.EXTERNAL_BODY) != 0,
			"%s keeps %s external-only in 1P" % [tag, head_mesh.name])

	if spec.id == Settings.Avatar.DEX:
		var has_hood := false
		var has_chain := false
		for m: MeshInstance3D in visual.upper_body_meshes:
			if m.name == &"CH_Hood":
				has_hood = true
			elif m.name == &"CH_Chain":
				has_chain = true
		_check(has_hood and has_chain, "Dex bone-weight classification includes CH_Hood and CH_Chain in upper_body_meshes")

	# Standing lookdown (-82 deg).
	player._set_crouching(false)
	await _frames(4)
	player._look_pitch = deg_to_rad(-82.0)
	player._apply_camera_pose(player._look_pitch)
	player._update_first_person_body_view()
	var expect_stand_cull := visual.collar_top_y > PlayerAvatarVisual.REFERENCE_STANDING_CAMERA_Y - PlayerAvatarVisual.STANDING_COLLAR_CLEARANCE
	var torso := player._first_person_torso as FirstPersonTorso
	if expect_stand_cull:
		_check(torso.visible and (visual.garment.layers & cam.cull_mask) == 0,
			"%s tall/collared outfit switches to 1P torso on steep lookdown (-82 deg)" % tag)
		for m: MeshInstance3D in visual.upper_body_meshes:
			_check((m.layers & cam.cull_mask) == 0, "%s culls %s on steep lookdown" % [tag, m.name])
	else:
		_check(not torso.visible and (visual.garment.layers & cam.cull_mask) != 0,
			"%s low-collar outfit preserves full standing lookdown" % tag)

	# Crouched lookdown (-82 deg): all avatars use 1P torso and cull all upper garments/accessories.
	player._set_crouching(true)
	for _i in 24:
		player._update_crouch_presentation(1.0 / 60.0)
	player._look_pitch = deg_to_rad(-82.0)
	player._apply_camera_pose(player._look_pitch)
	player._update_first_person_body_view()
	_check(torso.visible, "%s shows 1P torso on crouched lookdown" % tag)
	for m: MeshInstance3D in visual.upper_body_meshes:
		_check((m.layers & cam.cull_mask) == 0, "%s culls %s when crouched lookdown" % [tag, m.name])

	# Unarmed sprint stationary contract + active viewmodel sprint check.
	player._set_crouching(false)
	for _i in 24:
		player._update_crouch_presentation(1.0 / 60.0)
	player._look_pitch = 0.0
	player._apply_camera_pose(0.0)
	player.locomotion_animation = &"Run_loop"
	player._update_first_person_body_view()
	_check(not player._first_person_sleeves.visible and (visual.hands_mesh.layers & cam.cull_mask) == 0,
		"%s stationary Run_loop keeps body sleeves/hands hidden" % tag)

	# Active sprint moves into PistolHands fists for all avatars.
	for _i in 16:
		player.set_server_input(Vector2(0.0, -1.0), true, false, 0.0, 0.0)
		player._simulate_server_movement(1.0 / 60.0)
		player._process(1.0 / 60.0)
		await process_frame
	var view_hands := player._pistol_hands as PistolHands
	var sk_view := view_hands._skeleton
	var r_idx_prox := sk_view.find_bone(&"RightIndexProximal")
	var r_curl := sk_view.get_bone_rest(r_idx_prox).basis.get_rotation_quaternion().angle_to(
		sk_view.get_bone_pose_rotation(r_idx_prox))
	_check(view_hands.visible and not player._first_person_sleeves.visible and r_curl > 0.25,
		"%s active unarmed sprint drives curled PistolHands fists cleanly (curl=%.2f)" % [tag, r_curl])
	player.set_server_input(Vector2.ZERO, false, false, 0.0, 0.0)
	player.velocity = Vector3.ZERO
	player.locomotion_animation = &"Idle_loop"
	await _frames(4)

	# Balaclava mask fit & 1P layer isolation across all avatars.
	player.robber_mask_on = true
	for _i in 45:
		player._process(1.0 / 60.0)
		await process_frame
	var mask := player._balaclava as PlayerBalaclava
	_check(mask != null and mask._down.visible and (mask._down.layers & cam.cull_mask) == 0,
		"%s equips balaclava cleanly without blocking 1P camera" % tag)
	for hw: Node3D in mask._headwear:
		_check(not hw.visible, "%s hides headwear %s under balaclava" % [tag, hw.name])
	if spec.id != Settings.Avatar.HEIST_ROBBER:
		var m_verts: PackedVector3Array = mask._down.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var min_v_y := INF
		for v: Vector3 in m_verts:
			min_v_y = minf(min_v_y, v.y)
		var neck_max_r := 0.0
		for v: Vector3 in m_verts:
			if v.y < min_v_y + 0.04:
				neck_max_r = maxf(neck_max_r, Vector2(v.x, v.z).length())
		_check(neck_max_r < 0.128, "%s balaclava skirt tucks neatly around neck (max_r=%.3f)" % [tag, neck_max_r])

	# Switching to remote observer cleans up 1P torso/sleeves.
	player._is_local_player = false
	player._update_body_view_layers()
	player._update_first_person_body_view()
	_check(not torso.visible and not player._first_person_sleeves.visible and visual.garment.layers == 1,
		"%s cleans up 1P overlays for remote observers" % tag)

	player.queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
