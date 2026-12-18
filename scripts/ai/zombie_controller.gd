class_name ZombieController
extends CharacterBody3D
## Infected NPC built on BAG JOB's humanoid rig, DamageHitboxes and HumanoidRagdoll.

signal zombie_killed(zombie: ZombieController, headshot: bool)

enum Archetype { WALKER, RUNNER, BRUTE }

const ARCHETYPE_SCENES: Dictionary = {
	Archetype.WALKER: preload("res://scenes/characters/regular_citizen.tscn"),
	Archetype.RUNNER: preload("res://scenes/characters/jogger.tscn"),
	Archetype.BRUTE: preload("res://scenes/characters/bouncer.tscn"),
}

const ARCHETYPE_STATS: Dictionary = {
	Archetype.WALKER: {
		"health": 110.0,
		"speed": 2.45,
		"damage": 18.0,
		"cooldown": 1.15,
		"reach": 1.65,
		"reward": 60,
		"headshot_bonus": 40,
		"radius": 0.34,
		"height": 1.70,
		"walk_clip": &"Walk_loop",
		"run_clip": &"Flee_loop",
	},
	Archetype.RUNNER: {
		"health": 85.0,
		"speed": 4.65,
		"damage": 14.0,
		"cooldown": 0.80,
		"reach": 1.55,
		"reward": 85,
		"headshot_bonus": 45,
		"radius": 0.30,
		"height": 1.72,
		"walk_clip": &"Jog_loop",
		"run_clip": &"Flee_loop",
	},
	Archetype.BRUTE: {
		"health": 300.0,
		"speed": 1.85,
		"damage": 32.0,
		"cooldown": 1.45,
		"reach": 1.85,
		"reward": 160,
		"headshot_bonus": 90,
		"radius": 0.40,
		"height": 1.82,
		"walk_clip": &"Walk_loop",
		"run_clip": &"Walk_loop",
	},
}

const GROAN_STREAMS: Array[AudioStream] = [
	preload("res://assets/audio/zombie/zombie_groan_1.wav"),
	preload("res://assets/audio/zombie/zombie_groan_2.wav"),
	preload("res://assets/audio/zombie/zombie_groan_3.wav"),
	preload("res://assets/audio/zombie/zombie_groan_4.ogg"),
	preload("res://assets/audio/zombie/zombie_groan_5.ogg"),
]
const RUNNER_SNARL_STREAM: AudioStream = preload("res://assets/audio/zombie/zombie_runner_snarl.ogg")
const ATTACK_STREAMS: Array[AudioStream] = [
	preload("res://assets/audio/zombie/zombie_attack_1.wav"),
	preload("res://assets/audio/zombie/zombie_attack_2.wav"),
	preload("res://assets/audio/zombie/zombie_attack_3.wav"),
]
const DEATH_STREAMS: Array[AudioStream] = [
	preload("res://assets/audio/zombie/zombie_death_1.wav"),
	preload("res://assets/audio/zombie/zombie_death_2.wav"),
	preload("res://assets/audio/zombie/zombie_death_3.wav"),
]
const BULLET_HIT_STREAMS: Array[AudioStream] = [
	preload("res://assets/audio/zombie/zombie_bullet_hit_1.wav"),
	preload("res://assets/audio/zombie/zombie_bullet_hit_2.wav"),
]
const HEADSHOT_STREAM: AudioStream = preload("res://assets/audio/zombie/zombie_headshot.wav")
const STEP_STREAMS: Array[AudioStream] = [
	preload("res://assets/audio/footsteps/clips/footstep00.ogg"),
	preload("res://assets/audio/footsteps/clips/footstep01.ogg"),
	preload("res://assets/audio/footsteps/clips/footstep02.ogg"),
	preload("res://assets/audio/footsteps/clips/footstep03.ogg"),
]
const COMBAT_ARMOR_SCENE: PackedScene = preload("res://scenes/characters/combat_armor.tscn")

@export var archetype: Archetype = Archetype.WALKER
@export var health_scale := 1.0
@export var speed_scale := 1.0

var persona: Node3D
var agent: NavigationAgent3D
var target: Node3D
var cash_reward: int = 60
var headshot_bonus: int = 40

var _visual: ZombieVisual
var _collider: CollisionShape3D
var _animator: AnimationPlayer
var _groan_audio: AudioStreamPlayer3D
var _action_audio: AudioStreamPlayer3D
var _impact_audio: AudioStreamPlayer3D
var _step_audio: AudioStreamPlayer3D
var _stats: Dictionary = {}
var _prepared_clips: Dictionary[StringName, StringName] = {}
var _attack_cooldown := 0.0
var _attack_anim_time := 0.0
var _attack_hit_pending := false
var _hit_twitch := 0.0
var _groan_timer := 1.5
var _step_distance := 0.0
var _last_groan_idx := -1
var _last_hit_part := ""
var _dead := false
var _nav_repath_timer := 0.0
var _last_nav_target := Vector3.INF
var _rng := RandomNumberGenerator.new()
var _active_barricade: Node3D


func _ready() -> void:
	_rng.randomize()
	add_to_group(&"zombies")
	collision_layer = 1
	collision_mask = 13
	floor_snap_length = 0.30
	max_slides = 2
	_stats = ARCHETYPE_STATS.get(archetype, ARCHETYPE_STATS[Archetype.WALKER]) as Dictionary
	cash_reward = int(_stats.reward)
	headshot_bonus = int(_stats.headshot_bonus)

	var packed := ARCHETYPE_SCENES.get(archetype, ARCHETYPE_SCENES[Archetype.WALKER]) as PackedScene
	persona = packed.instantiate() as Node3D
	persona.name = "Persona"
	persona.set("patrol_enabled", false)
	persona.set("animation_name", &"Idle_loop")
	persona.set("maximum_health", float(_stats.health) * health_scale)
	# Compact zombie meshes before add_child() so Hitbox profile builds against ~10k tris instead of ~198k tris.
	ZombieVisual.prepare_persona_meshes(persona, int(archetype))
	var hitboxes := persona.get_node_or_null(^"DamageHitboxes") as HumanoidHitboxController
	if hitboxes != null:
		hitboxes.rebuild_skin_wounds = false
		hitboxes.physics_areas_enabled = false
	add_child(persona)

	var standing := persona.get_node_or_null(^"CollisionBody") as CollisionObject3D
	if standing != null:
		standing.collision_layer = 0
		standing.collision_mask = 0
	if hitboxes != null:
		for child: Node in hitboxes.get_children():
			var hb := child as DamageHitbox
			if hb != null:
				hb.hit_registered.connect(_on_hitbox_hit)

	if archetype == Archetype.BRUTE:
		var armor := COMBAT_ARMOR_SCENE.instantiate() as CombatArmor
		armor.armor_rating = 70.0
		armor.max_armor_durability = 140.0
		persona.add_child(armor)

	if persona.has_signal(&"died"):
		persona.connect(&"died", _on_persona_died)

	_visual = ZombieVisual.new()
	_visual.name = "ZombieVisual"
	persona.add_child(_visual)
	_visual.setup(persona, int(archetype))

	var capsule := CapsuleShape3D.new()
	capsule.radius = float(_stats.radius)
	capsule.height = float(_stats.height)
	_collider = CollisionShape3D.new()
	_collider.name = "Collider"
	_collider.shape = capsule
	_collider.position.y = capsule.height * 0.5
	add_child(_collider)

	agent = NavigationAgent3D.new()
	agent.name = "Agent"
	agent.radius = float(_stats.radius)
	agent.height = float(_stats.height)
	agent.path_desired_distance = 0.55
	agent.target_desired_distance = 1.0
	add_child(agent)

	_animator = persona.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_setup_audio()
	_groan_timer = _rng.randf_range(0.8, 3.8)


func _setup_audio() -> void:
	_groan_audio = AudioStreamPlayer3D.new()
	_groan_audio.name = "GroanAudio"
	_groan_audio.bus = &"SFX"
	_groan_audio.max_distance = 26.0
	_groan_audio.unit_size = 2.4
	add_child(_groan_audio)

	_action_audio = AudioStreamPlayer3D.new()
	_action_audio.name = "ActionAudio"
	_action_audio.bus = &"SFX"
	_action_audio.max_distance = 24.0
	_action_audio.unit_size = 2.5
	add_child(_action_audio)

	_impact_audio = AudioStreamPlayer3D.new()
	_impact_audio.name = "ImpactAudio"
	_impact_audio.bus = &"SFX"
	_impact_audio.max_distance = 22.0
	_impact_audio.unit_size = 2.2
	add_child(_impact_audio)

	_step_audio = AudioStreamPlayer3D.new()
	_step_audio.name = "StepAudio"
	_step_audio.bus = &"SFX"
	_step_audio.max_distance = 16.0
	_step_audio.unit_size = 1.6
	_step_audio.volume_db = -11.0
	add_child(_step_audio)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if not multiplayer.is_server():
		return
	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	_hit_twitch = maxf(_hit_twitch - delta * 4.5, 0.0)
	_groan_timer -= delta
	if _groan_timer <= 0.0:
		_play_groan()
		_groan_timer = _rng.randf_range(2.6, 5.4)

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0

	target = _resolve_target()
	var move_speed := 0.0
	var barricade := _find_blocking_barricade()
	_active_barricade = barricade

	if barricade != null:
		_face_point(barricade.global_position, delta, 9.0)
		velocity.x = 0.0
		velocity.z = 0.0
		if _attack_cooldown <= 0.0:
			_start_attack()
	elif is_instance_valid(target):
		var dist := _flat_distance(global_position, target.global_position)
		var reach := float(_stats.reach)
		if dist <= reach:
			_face_point(target.global_position, delta, 11.0)
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
			if _attack_cooldown <= 0.0:
				_start_attack()
		else:
			var next_pos := target.global_position
			if NavigationServer3D.map_get_iteration_id(agent.get_navigation_map()) > 0:
				_nav_repath_timer -= delta
				if _nav_repath_timer <= 0.0 or _last_nav_target.distance_squared_to(target.global_position) > 0.36:
					agent.target_position = target.global_position
					_last_nav_target = target.global_position
					_nav_repath_timer = 0.18 + float(get_instance_id() % 7) * 0.02
				var nav_next := agent.get_next_path_position()
				if nav_next.distance_squared_to(global_position) > 0.01:
					next_pos = nav_next
			var flat_dir := Vector3(next_pos.x - global_position.x, 0.0, next_pos.z - global_position.z)
			var dir_norm := Vector3.ZERO
			if flat_dir.length_squared() > 0.001:
				dir_norm = flat_dir.normalized()
			var sep := _zombie_separation()
			var steer := dir_norm + sep * 0.85
			if steer.length_squared() > 0.001:
				var desired := steer.normalized() * float(_stats.speed) * speed_scale
				velocity.x = move_toward(velocity.x, desired.x, 12.0 * delta)
				velocity.z = move_toward(velocity.z, desired.z, 12.0 * delta)
				_face_point(global_position + steer, delta, 8.0)
				move_speed = Vector2(velocity.x, velocity.z).length()
	else:
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)

	move_and_slide()
	_advance_attack(delta)
	_advance_footsteps(move_speed, delta)
	var max_spd := maxf(float(_stats.speed) * speed_scale, 0.1)
	var move_weight := clampf(move_speed / max_spd, 0.0, 1.0)
	_update_locomotion_clip(move_weight)
	var attack_weight := clampf(_attack_anim_time / 0.36, 0.0, 1.0) if _attack_anim_time > 0.0 else 0.0
	_visual.update_pose(delta, move_weight, attack_weight, _hit_twitch)


func _start_attack() -> void:
	_attack_cooldown = float(_stats.cooldown)
	_attack_anim_time = 0.36
	_attack_hit_pending = true
	if _action_audio != null and not _action_audio.playing:
		var stream := RUNNER_SNARL_STREAM if (archetype == Archetype.RUNNER and _rng.randf() < 0.65) else _pick_stream(ATTACK_STREAMS)
		var pitch := _voice_pitch(0.92, 1.10)
		_play_spatial(_action_audio, stream, -1.0, pitch)


func _advance_attack(delta: float) -> void:
	if _attack_anim_time <= 0.0:
		return
	_attack_anim_time = maxf(_attack_anim_time - delta, 0.0)
	if _attack_hit_pending and _attack_anim_time <= 0.18:
		_attack_hit_pending = false
		_deliver_melee_hit()


func _deliver_melee_hit() -> void:
	if _dead or not multiplayer.is_server():
		return
	var dmg := float(_stats.damage)
	if is_instance_valid(_active_barricade) and _active_barricade.has_method("apply_zombie_hit"):
		if _flat_distance(global_position, _active_barricade.global_position) <= 2.2:
			_active_barricade.call("apply_zombie_hit", dmg)
			return
	if is_instance_valid(target) and _flat_distance(global_position, target.global_position) <= float(_stats.reach) + 0.35:
		if target.has_method("apply_weapon_damage"):
			target.call("apply_weapon_damage", dmg, "melee")
		if target.has_method("play_zombie_hit_feedback"):
			target.call("play_zombie_hit_feedback", dmg, global_position)


func _zombie_separation() -> Vector3:
	var push := Vector3.ZERO
	var parent := get_parent()
	if parent == null:
		return push
	var min_sep := 0.82
	var min_sep_sq := min_sep * min_sep
	for sibling: Node in parent.get_children():
		var other := sibling as ZombieController
		if other == null or other == self or other._dead:
			continue
		var diff_x := global_position.x - other.global_position.x
		var diff_z := global_position.z - other.global_position.z
		var dist_sq := diff_x * diff_x + diff_z * diff_z
		if dist_sq > 0.0001 and dist_sq < min_sep_sq:
			var dist := sqrt(dist_sq)
			var strength := (min_sep - dist) / min_sep
			push.x += (diff_x / dist) * strength
			push.z += (diff_z / dist) * strength
	return push


func _find_blocking_barricade() -> Node3D:
	if not is_instance_valid(target):
		return null
	var to_target := Vector3(target.global_position.x - global_position.x, 0.0, target.global_position.z - global_position.z)
	if to_target.length_squared() < 0.01:
		return null
	var forward := to_target.normalized()
	for node: Node in get_tree().get_nodes_in_group(&"zombie_barricades"):
		var barricade := node as Node3D
		if barricade == null or barricade.get_world_3d() != get_world_3d():
			continue
		if barricade.has_method("is_breached") and bool(barricade.call("is_breached")):
			continue
		var offset := barricade.global_position - global_position
		offset.y = 0.0
		var dist := offset.length()
		if dist <= 1.85 and (dist < 0.35 or offset.normalized().dot(forward) > 0.2):
			return barricade
	return null


func _resolve_target() -> Node3D:
	var best: Node3D
	var best_dist := INF
	var world := get_world_3d()
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var player := node as Node3D
		if player == null or player.get_world_3d() != world or player.get("_is_dead"):
			continue
		var d := global_position.distance_squared_to(player.global_position)
		if d < best_dist:
			best_dist = d
			best = player
	if best == null:
		var root_node := get_tree().current_scene
		if root_node != null:
			for child: Node in root_node.get_children():
				if child.has_method("apply_weapon_damage") and child is CharacterBody3D and not child.get("_is_dead"):
					var node3d := child as Node3D
					var d := global_position.distance_squared_to(node3d.global_position)
					if d < best_dist:
						best_dist = d
						best = node3d
	return best


func _face_point(point: Vector3, delta: float, turn_speed: float) -> void:
	var dir := Vector3(point.x - global_position.x, 0.0, point.z - global_position.z)
	if dir.length_squared() < 0.0004:
		return
	var yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * turn_speed, 0.0, 1.0))


func _update_locomotion_clip(move_weight: float) -> void:
	if _animator == null or persona == null:
		return
	var desired := StringName(_stats.walk_clip) if move_weight > 0.15 else &"Idle_loop"
	if not _prepared_clips.has(desired):
		var resolved := persona.call("_resolve_animation", desired) as StringName if persona.has_method("_resolve_animation") else desired
		if resolved != StringName() and persona.has_method("_prepare_animation"):
			resolved = persona.call("_prepare_animation", resolved) as StringName
		_prepared_clips[desired] = resolved
	var clip := _prepared_clips.get(desired, StringName()) as StringName
	if clip != StringName() and _animator.current_animation != clip:
		_animator.play(clip, 0.18)
	_animator.speed_scale = lerpf(0.75, 1.15, move_weight) if archetype != Archetype.RUNNER else lerpf(0.9, 1.25, move_weight)


func _play_groan() -> void:
	if _dead or _groan_audio == null or _groan_audio.playing:
		return
	var stream: AudioStream
	if archetype == Archetype.RUNNER and _rng.randf() < 0.45:
		stream = RUNNER_SNARL_STREAM
	else:
		var idx := _rng.randi_range(0, GROAN_STREAMS.size() - 1)
		if GROAN_STREAMS.size() > 1 and idx == _last_groan_idx:
			idx = (idx + 1) % GROAN_STREAMS.size()
		_last_groan_idx = idx
		stream = GROAN_STREAMS[idx]
	var vol := -1.5 if archetype == Archetype.BRUTE else -3.5
	_play_spatial(_groan_audio, stream, vol, _voice_pitch(0.86, 1.06))


func _advance_footsteps(move_speed: float, delta: float) -> void:
	if _dead or _step_audio == null or move_speed < 0.45 or not is_on_floor():
		return
	_step_distance += move_speed * delta
	var stride := 0.72 if archetype == Archetype.RUNNER else 0.85
	if _step_distance >= stride:
		_step_distance -= stride
		var vol := -8.5 if archetype == Archetype.BRUTE else (-10.0 if archetype == Archetype.RUNNER else -12.5)
		var pitch := _rng.randf_range(0.78, 0.90) if archetype == Archetype.BRUTE else _rng.randf_range(0.92, 1.12)
		_play_spatial(_step_audio, _pick_stream(STEP_STREAMS), vol, pitch)


func _pick_stream(pool: Array[AudioStream]) -> AudioStream:
	return pool[_rng.randi_range(0, pool.size() - 1)]


func _voice_pitch(min_scale: float, max_scale: float) -> float:
	if archetype == Archetype.BRUTE:
		return _rng.randf_range(0.70, 0.83)
	if archetype == Archetype.RUNNER:
		return _rng.randf_range(1.06, 1.24)
	return _rng.randf_range(min_scale, max_scale)


func _play_spatial(player: AudioStreamPlayer3D, stream: AudioStream, volume_db: float, pitch: float) -> void:
	if player == null or stream == null:
		return
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


func apply_weapon_damage(damage: float, body_part: String) -> void:
	if _dead or not multiplayer.is_server():
		return
	_last_hit_part = body_part
	_hit_twitch = 1.0
	if is_instance_valid(persona) and persona.has_method("apply_weapon_damage"):
		persona.call("apply_weapon_damage", damage, body_part)


func _on_hitbox_hit(body_part: String, _multiplier: float) -> void:
	_last_hit_part = body_part
	_hit_twitch = 1.0
	if not _dead and _impact_audio != null:
		if body_part == "head":
			_play_spatial(_impact_audio, HEADSHOT_STREAM, 0.5, _rng.randf_range(0.94, 1.06))
		else:
			_play_spatial(_impact_audio, _pick_stream(BULLET_HIT_STREAMS), -3.0, _rng.randf_range(0.90, 1.12))


func _on_persona_died() -> void:
	if _dead:
		return
	_dead = true
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	if _visual != null:
		_visual.set_alive(false)
		_visual.disable_corpse_shadows(persona)
	if persona != null:
		persona.set_process(false)
		var hitboxes := persona.get_node_or_null(^"DamageHitboxes") as HumanoidHitboxController
		if hitboxes != null:
			hitboxes.disable_for_corpse()
		var injuries := persona.get_node_or_null(^"BulletInjuries")
		if injuries != null:
			injuries.set_physics_process(false)
		var ragdoll := persona.get_node_or_null(^"Ragdoll") as HumanoidRagdoll
		if ragdoll != null:
			ragdoll.max_settle_time = 1.8
			ragdoll.disable_physics_on_park = true
		if _animator != null:
			_animator.active = false
	if _groan_audio != null and _groan_audio.playing:
		_groan_audio.stop()
	if _action_audio != null:
		_play_spatial(_action_audio, _pick_stream(DEATH_STREAMS), -1.0, _voice_pitch(0.90, 1.08))
	zombie_killed.emit(self, _last_hit_part == "head")


func is_dead() -> bool:
	return _dead


func get_health() -> float:
	return float(persona.get("_health")) if is_instance_valid(persona) else 0.0


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
