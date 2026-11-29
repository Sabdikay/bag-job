extends CharacterBody3D
## Offline combat-lab adapter. Existing persona owns damage and ragdoll.
enum State { PATROL, INVESTIGATE, COMBAT, SEARCH, DEAD }
@export var target_path: NodePath
@export var patrol_points: PackedVector3Array
@export var sight_range: float = 22.0
@export var field_of_view: float = 100.0
@export var reaction_time: float = 0.65
@export var search_duration: float = 18.0
@export var weapon_draw_time: float = 0.6
@export var weapon_profile: WeaponProfile = preload("res://assets/weapons/profiles/pistol.tres")
var weapon_draw_weight: float = 0.0
var _unarmed_idle: StringName
var _unarmed_walk: StringName
var _smoothed_aim := Vector3.FORWARD
var _blocked_crouch_position := Vector3.INF
var state: State = State.PATROL
var suspicion: float = 0.0
var last_known := Vector3.ZERO
var shots_fired: int = 0
var _scan: float = 0.0
var _memory: float = 0.0
var _cooldown: float = 0.0
var _corner: int = 0
var _visible: bool = false
var _rng := RandomNumberGenerator.new()
var target: CharacterBody3D
var persona: Node3D
var agent: NavigationAgent3D
var gun: PistolAction
var weapon_mount: Node3D
var status: Label3D
var _animation: AnimationPlayer
var _body_aim: PistolBodyAim
var _shot_audio: AudioStreamPlayer3D
var _repath: float = 0.0
var is_crouching: bool = false
var _stance_time: float = 0.0
var _cover_target := Vector3.INF
var _cover_threat := Vector3.INF
var _cover_timer: float = 0.0
var _peek_scan: float = 0.0
var _search_points: Array[Vector3] = []
var _search_index: int = 0
var _search_pause: float = 0.0

func _ready() -> void:
	_rng.randomize()
	add_to_group("guard_ai")
	target = get_node(target_path) as CharacterBody3D
	persona = get_child(0) as Node3D
	persona.set("patrol_enabled", false)
	var standing := persona.get_node("CollisionBody") as CollisionObject3D
	standing.collision_layer = 0
	standing.collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)
	agent = NavigationAgent3D.new()
	# Recast's voxel surface sits above the collider floor. Follow it at feet height.
	agent.path_height_offset = 0.5
	agent.path_desired_distance = 0.3
	agent.target_desired_distance = 0.6
	add_child(agent)
	var hitboxes := persona.get_node("DamageHitboxes") as HumanoidHitboxController
	var skeleton := hitboxes.get_skeleton()
	if skeleton != null and skeleton.find_bone("RightHand") >= 0:
		var attachment := preload("res://scenes/objects/pistol_body.tscn").instantiate() as BoneAttachment3D
		skeleton.add_child(attachment)
		attachment.visible = false
		weapon_mount = attachment
		gun = attachment.get_child(0) as PistolAction
		gun.fired.connect(_fire)
		_body_aim = preload("res://scripts/ai/guard_pose.gd").new() as PistolBodyAim
		skeleton.add_child(_body_aim)
		_body_aim.setup(attachment)
	else:
		weapon_mount = Node3D.new()
		weapon_mount.position = Vector3(0.25, 1.25, 0.35)
		add_child(weapon_mount)
		gun = preload("res://assets/weapons/beretta_92fs/beretta_action.tscn").instantiate() as PistolAction
		weapon_mount.add_child(gun)
		gun.fired.connect(_fire)
	_animation = persona.get("_animation_player") as AnimationPlayer
	if _animation != null and skeleton != null:
		var source := preload("res://assets/characters/cool_guy/pistol_locomotion.tres") as AnimationLibrary
		var library := AnimationLibrary.new()
		var root_node := _animation.get_node(_animation.root_node)
		var skeleton_path := root_node.get_path_to(skeleton)
		for clip_name: StringName in source.get_animation_list():
			var clip := source.get_animation(clip_name).duplicate() as Animation
			for track in range(clip.get_track_count() - 1, -1, -1):
				var path := clip.track_get_path(track)
				if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D or path.get_subname_count() == 0 or skeleton.find_bone(path.get_subname(0)) < 0:
					clip.remove_track(track)
				else:
					clip.track_set_path(track, NodePath("%s:%s" % [skeleton_path, path.get_concatenated_subnames()]))
			library.add_animation(clip_name, clip)
		_animation.add_animation_library(&"armed", library)
	if _animation != null:
		_unarmed_idle = persona.call("_resolve_animation", &"Idle")
		_unarmed_walk = persona.call("_resolve_animation", &"Walk_loop")
		_unarmed_idle = persona.call("_prepare_animation", _unarmed_idle)
		_unarmed_walk = persona.call("_prepare_animation", _unarmed_walk)
		# Reset and sample on one clock. A physics reset followed by an idle
		# animation update exposed rest-pose arms between the two callbacks.
		_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	weapon_mount.visible = false
	if _body_aim != null:
		_body_aim.active = false
	_smoothed_aim = global_basis.z
	_shot_audio = AudioStreamPlayer3D.new()
	_shot_audio.stream = preload("res://assets/audio/pistol/pistol_shot.mp3")
	_shot_audio.bus = &"SFX"
	add_child(_shot_audio)
	status = Label3D.new()
	status.position.y = 2.2
	status.font_size = 28
	status.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(status)

func _physics_process(delta: float) -> void:
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	if persona.call("is_dead") or persona.call("is_knocked_out"):
		state = State.DEAD
		if _body_aim != null:
			_body_aim.active = false
		is_crouching = false
		collision_layer = 0
		gun.visible = false
		status.visible = false
		return
	_scan -= delta
	_cooldown -= delta
	_memory = maxf(0.0, _memory - delta)
	_repath -= delta
	_cover_timer -= delta
	_peek_scan -= delta
	_stance_time -= delta
	if _stance_time <= 0.0:
		is_crouching = state == State.COMBAT and weapon_draw_weight >= 1.0 and _visible and global_position.distance_to(last_known) < 12.0 and Vector2(velocity.x, velocity.z).length() < 0.2 and global_position.distance_to(_blocked_crouch_position) > 1.0 and has_clear_shot(global_position + Vector3.UP * 0.95)
		_stance_time = 2.5
	var capsule := (get_node_or_null("CollisionShape3D") as CollisionShape3D)
	if capsule != null:
		(capsule.shape as CapsuleShape3D).height = 1.25 if is_crouching else 1.8
		capsule.position.y = 0.625 if is_crouching else 0.9
	if _scan <= 0.0:
		_scan = 0.15
		_visible = can_see_target()
		if _visible:
			last_known = target.global_position
			_memory = search_duration
			suspicion = minf(1.0, suspicion + 0.15 / reaction_time)
		elif _memory <= 0.0:
			suspicion = maxf(0.0, suspicion - 0.04)
	# Seeing over cover does not mean the lowered pistol can shoot over it.
	# Stand rather than endlessly firing into the near face of the wall.
	if is_crouching and _visible and not has_clear_shot(gun.global_position):
		is_crouching = false
		_blocked_crouch_position = global_position
		_stance_time = 2.5
	if _visible and suspicion >= 1.0:
		state = State.COMBAT
	elif state == State.COMBAT and not _visible:
		state = State.SEARCH
		_cover_target = Vector3.INF
		_search_points.clear()
		_search_index = 0
		_search_pause = 0.0
	elif _visible and state == State.PATROL:
		state = State.INVESTIGATE
	elif _memory <= 0.0 and not _visible:
		state = State.PATROL
	if state != State.COMBAT:
		is_crouching = false
	var draw_weapon := state == State.COMBAT or (state == State.SEARCH and suspicion >= 1.0)
	weapon_draw_weight = move_toward(weapon_draw_weight, 1.0 if draw_weapon else 0.0, delta / maxf(weapon_draw_time, 0.01))
	weapon_mount.visible = weapon_draw_weight >= 0.75
	var destination := last_known
	if state == State.SEARCH:
		destination = _search_destination(delta)
	if state == State.COMBAT and _cover_timer <= 0.0:
		_cover_timer = 2.0
		_cover_target = _choose_cover()
		_cover_threat = last_known
	if state == State.COMBAT and _cover_target.is_finite() and _cover_threat.distance_to(last_known) < 4.0:
		destination = _cover_target
	if state == State.COMBAT and _visible and not is_crouching and _peek_scan <= 0.0 and not has_clear_shot(gun.global_position):
		_peek_scan = 0.5
		var firing_position := _find_firing_position()
		if firing_position.is_finite():
			_cover_target = firing_position
			_cover_threat = last_known
			destination = firing_position
	if state == State.PATROL and not patrol_points.is_empty():
		destination = patrol_points[_corner]
		if global_position.distance_to(destination) < 0.7:
			_corner = (_corner + 1) % patrol_points.size()
	var offset := destination - global_position
	offset.y = 0.0
	var desired_velocity := Vector3.ZERO
	if state != State.COMBAT or offset.length() > 8.0 or not has_clear_shot(gun.global_position) or (_cover_target.is_finite() and global_position.distance_to(destination) > 0.7):
		if NavigationServer3D.map_get_iteration_id(agent.get_navigation_map()) > 0:
			if _repath <= 0.0 and agent.target_position.distance_to(destination) > 0.6:
				agent.target_position = destination
				_repath = 0.3
			var direction := agent.get_next_path_position() - global_position
			direction.y = 0.0
			if not agent.is_navigation_finished():
				direction = direction.normalized()
				desired_velocity = direction * (1.1 if is_crouching else 2.0)
	velocity.x = move_toward(velocity.x, desired_velocity.x, 5.0 * delta)
	velocity.z = move_toward(velocity.z, desired_velocity.z, 5.0 * delta)
	if state == State.COMBAT:
		offset = last_known - global_position
		offset.y = 0.0
	var facing := offset if state == State.COMBAT else Vector3(velocity.x, 0, velocity.z)
	if state == State.SEARCH and facing.length() < 0.1:
		# Deliberately inspect the area rather than stare at the last path node.
		rotation.y += delta * 1.5
	if facing.length() > 0.1:
		rotation.y = rotate_toward(rotation.y, atan2(facing.x, facing.z), delta * 3.5)
	velocity.y -= 9.8 * delta
	move_and_slide()
	if _animation != null and _body_aim != null:
		var moving := Vector2(velocity.x, velocity.z).length() > 0.1 and not is_crouching
		var clip := StringName("armed/Walk" if moving else "armed/Idle") if weapon_draw_weight > 0.001 else (_unarmed_walk if moving else _unarmed_idle)
		# Translation tracks were removed on retargeting. Restore every bone,
		# including unanimated intermediates, before evaluating the next pose.
		var skeleton := _body_aim.get_skeleton()
		skeleton.reset_bone_poses()
		if clip != &"" and _animation.current_animation != clip:
			_animation.play(clip, 0.3)
		_animation.advance(delta)
	if _body_aim != null:
		_body_aim.active = weapon_draw_weight > 0.001
		_body_aim.influence = smoothstep(0.0, 1.0, weapon_draw_weight)
		_body_aim.set("crouch_weight", move_toward(float(_body_aim.get("crouch_weight")), 1.0 if is_crouching else 0.0, delta * 3.0))
		# Do not feed the previously modified hand/muzzle position back into
		# its own aim solver, especially while crouching or blending clips.
		var anchor := global_position + Vector3.UP * (1.35 - 0.32 * float(_body_aim.get("crouch_weight")))
		var direction := (last_known + Vector3.UP * 1.1 - anchor).normalized()
		_smoothed_aim = _smoothed_aim.slerp(direction, 1.0 - exp(-10.0 * delta)).normalized()
		_body_aim.aim_direction = _smoothed_aim
		_body_aim.ads_weight = move_toward(_body_aim.ads_weight, 0.8 if state == State.COMBAT else 0.0, delta * 8.0)
		_body_aim.shot_age = minf(_body_aim.shot_age + delta, 1.0)
	if state == State.COMBAT and weapon_draw_weight >= 1.0 and _visible and _cooldown <= 0.0 and has_clear_shot(gun.global_position):
		var aim := target.global_position + Vector3.UP * 1.1
		if _body_aim == null:
			weapon_mount.look_at(aim)
		if global_basis.z.dot(offset.normalized()) > 0.95:
			if gun.ammo <= 0:
				gun.reload()
			else:
				gun.fire()
			_cooldown = 0.6
	status.text = State.keys()[state] + "  " + str(roundi(float(persona.call("get_health"))))

func can_see_target() -> bool:
	if persona.is_flash_blind() or not is_instance_valid(target) or target.get("_is_dead"):
		return false
	var start := global_position + Vector3.UP * 1.6
	var end := target.global_position + Vector3.UP * 1.1
	if GrenadeBurst.blocks_sight(self, start, end):
		return false
	var offset := end - start
	if offset.length() > sight_range:
		return false
	var view_angle := maxf(field_of_view, 150.0) if suspicion >= 1.0 and _memory > 0.0 else field_of_view
	if global_basis.z.dot(offset.normalized()) < cos(deg_to_rad(view_angle * 0.5)):
		return false
	var query := PhysicsRayQueryParameters3D.create(start, end, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == target

func hear_noise(at: Vector3, radius: float) -> void:
	if state == State.DEAD or global_position.distance_to(at) > radius:
		return
	last_known = at
	_memory = maxf(_memory, search_duration if suspicion >= 1.0 else 5.0)
	if state != State.COMBAT:
		state = State.SEARCH if suspicion >= 1.0 else State.INVESTIGATE
		_search_points.clear()
		_search_index = 0
		_search_pause = 0.0

func _fire(muzzle: Transform3D) -> void:
	if _body_aim != null:
		_body_aim.shot_age = 0.0
	if state != State.COMBAT or weapon_draw_weight < 1.0 or not multiplayer.is_server() or not can_see_target() or not has_clear_shot(muzzle.origin):
		return
	shots_fired += 1
	_shot_audio.play()
	var aim := target.global_position + Vector3.UP * 1.1
	aim += Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.3, 0.3), 0)
	var query := PhysicsRayQueryParameters3D.create(muzzle.origin, muzzle.origin + (aim - muzzle.origin).normalized() * sight_range, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.get("collider") == target:
		var controller := target.get_node_or_null("DamageHitboxes") as HumanoidHitboxController
		if controller == null:
			return
		var surface := controller.intersect_shot(query.from, query.to)
		if not surface.is_empty():
			var region := surface.collider as DamageHitbox
			var shot := WeaponHit.new(weapon_profile, surface, query.to - query.from, query.from)
			controller.spawn_injury_effect(surface.position, surface.normal, region, surface, shot.covered)
			region.register_hit(surface.position, surface.normal, shot.covered)
			PistolWeapon.DAMAGE_RULES.apply_hit(target, shot)

func apply_weapon_damage(damage: float, body_part: String) -> void:
	# Makes the outer movement capsule recognizable to the shared weapon tracer.
	# Skin hitboxes remain on the existing persona and retain their multipliers.
	persona.call("apply_weapon_damage", damage, body_part)

func _choose_cover() -> Vector3:
	var best := Vector3.INF
	var score := INF
	for marker: Node in get_tree().get_nodes_in_group("guard_cover"):
		var point := (marker as Node3D).global_position
		var query := PhysicsRayQueryParameters3D.create(last_known + Vector3.UP * 1.4, point + Vector3.UP * 0.8, 1, [get_rid(), target.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			continue
		# Cover must also offer a standing firing lane. Full-height walls are
		# occluders, not useful firing positions.
		if not has_clear_shot(point + Vector3.UP * 1.45):
			continue
		var occupied := false
		for other: Node in get_tree().get_nodes_in_group("guard_ai"):
			if other != self and (other as Node3D).global_position.distance_to(point) < 1.3:
				occupied = true
		if occupied:
			continue
		var candidate := global_position.distance_squared_to(point)
		if candidate < score:
			score = candidate
			best = point
	return best

func has_clear_shot(from: Vector3) -> bool:
	if not is_instance_valid(target):
		return false
	var query := PhysicsRayQueryParameters3D.create(from, target.global_position + Vector3.UP * 1.1, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == target

func _find_firing_position() -> Vector3:
	var map := agent.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return Vector3.INF
	for offset: Vector3 in [global_basis.x * 1.5, -global_basis.x * 1.5, global_basis.x * 3.0, -global_basis.x * 3.0]:
		var candidate := NavigationServer3D.map_get_closest_point(map, global_position + offset)
		candidate.y = global_position.y
		if candidate.distance_to(global_position) < 0.6 or not has_clear_shot(candidate + Vector3.UP * 1.15):
			continue
		var path := NavigationServer3D.map_get_path(map, global_position, candidate, true)
		if path.size() >= 2:
			return candidate
	return Vector3.INF

func _search_destination(delta: float) -> Vector3:
	# First pursue the last witnessed position, never the hidden player's
	# current transform. Then inspect reachable neighbouring positions.
	if _search_points.is_empty():
		_search_points.append(last_known)
		var map := agent.get_navigation_map()
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			for offset: Vector3 in [Vector3(3, 0, 0), Vector3(0, 0, 3), Vector3(-3, 0, 0), Vector3(0, 0, -3)]:
				var point := NavigationServer3D.map_get_closest_point(map, last_known + offset)
				point.y = last_known.y
				_search_points.append(point)
	var destination := _search_points[_search_index]
	if Vector2(global_position.x - destination.x, global_position.z - destination.z).length() < 0.8:
		_search_pause += delta
		if _search_pause >= 1.2:
			_search_pause = 0.0
			_search_index = (_search_index + 1) % _search_points.size()
	return _search_points[_search_index]

func _exit_tree() -> void:
	if is_instance_valid(_shot_audio):
		_shot_audio.stop()
		_shot_audio.stream = null
