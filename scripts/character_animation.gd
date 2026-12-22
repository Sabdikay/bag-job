extends Node3D
## Plays an animation from an imported character GLB without changing its library.

signal died
var _flash_remaining: float = 0.0
# DamageCalculator emits this after applying damage to a leg.
@warning_ignore("unused_signal")
signal leg_hit(hit: WeaponHit)

@export var animation_name: StringName = &"Idle"
@export var maximum_health: float = 100.0
@export var patrol_enabled: bool = false
@export var patrol_speed: float = 0.65
@export var patrol_min: Vector3 = Vector3.ZERO
@export var patrol_max: Vector3 = Vector3.ZERO
@export var patrol_animation: StringName = &"Walk_loop"

var _injuries: BulletInjuries
# Both names share the HP used by injuries, death and round restart.
var max_health: float:
	get:
		return maximum_health
	set(value):
		maximum_health = value
var current_health: float:
	get:
		return _health
var _health: float
var _dead: bool = false
var _knocked_out: bool = false
var _fall_tween: Tween
var _patrol_target: Vector3
var _patrol_corner: int = 0
var _animation_player: AnimationPlayer
var _patrol_animation_resolved: StringName
var _reset_generation: int = 0
var _ragdoll: HumanoidRagdoll
var _eye_motion: NPCEyeMotion

static var _repaired_animation_cache: Dictionary = {}


func _ready() -> void:
	add_to_group(GameGrenade.FLASH_TARGETS)
	_ragdoll = HumanoidRagdoll.new()
	_ragdoll.name = "Ragdoll"
	add_child(_ragdoll)
	_injuries = BulletInjuries.new()
	_injuries.name = "BulletInjuries"
	add_child(_injuries)
	_injuries.setup(get_node("DamageHitboxes"))
	_injuries.fatal_bleeding.connect(func() -> void: apply_weapon_damage(_health, "bleed_out"))
	_health = maximum_health
	_animation_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _animation_player == null:
		push_error("Character '%s' has no imported AnimationPlayer." % name)
		return
	var initial_animation := patrol_animation if patrol_enabled else animation_name
	var resolved_animation := _resolve_animation(initial_animation)
	if resolved_animation == StringName():
		push_error("Character '%s' has no animation '%s'." % [name, initial_animation])
		return
	resolved_animation = _prepare_animation(resolved_animation)
	_patrol_animation_resolved = resolved_animation
	_animation_player.play(resolved_animation)
	_eye_motion = NPCEyeMotion.new()
	_eye_motion.name = "EyeMotion"
	var hitboxes := get_node_or_null("DamageHitboxes") as HumanoidHitboxController
	var skeleton := hitboxes.get_skeleton() if hitboxes != null else null
	if skeleton != null:
		skeleton.add_child(_eye_motion)
		_eye_motion.setup(_animation_player, skeleton)
		_eye_motion.overlay_enabled = String(resolved_animation).begins_with("Walk")
	if patrol_enabled:
		_patrol_target = _patrol_point(_patrol_corner)


func _process(delta: float) -> void:
	_flash_remaining = maxf(0.0, _flash_remaining - delta)
	if _eye_motion != null and _animation_player != null:
		_eye_motion.overlay_enabled = not _dead and not _knocked_out and String(_animation_player.current_animation).begins_with("Walk")
	if not patrol_enabled or _dead or _knocked_out or is_flash_blind():
		return
	var offset := _patrol_target - position
	offset.y = 0.0
	if offset.length_squared() < 0.04:
		_patrol_corner = (_patrol_corner + 1) % 4
		_patrol_target = _patrol_point(_patrol_corner)
		offset = _patrol_target - position
		offset.y = 0.0
	if offset.length_squared() > 0.001:
		var direction := offset.normalized()
		var step := minf(patrol_speed * delta, offset.length())
		if _blocked_ahead(direction, step + 0.35):
			_patrol_corner = (_patrol_corner + 1) % 4
			_patrol_target = _patrol_point(_patrol_corner)
			return
		position += direction * step
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), delta * 6.0)
		if _animation_player != null:
			if _patrol_animation_resolved != StringName() and _animation_player.current_animation != _patrol_animation_resolved:
				_animation_player.play(_patrol_animation_resolved)


func _blocked_ahead(direction: Vector3, distance: float) -> bool:
	var space_state := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.9,
		global_position + Vector3.UP * 0.9 + direction * distance
	)
	query.collision_mask = 1
	query.exclude = [get_node("CollisionBody").get_rid()]
	return not space_state.intersect_ray(query).is_empty()


func _resolve_animation(requested: StringName) -> StringName:
	if _animation_player == null:
		return StringName()
	if _animation_player.has_animation(requested):
		return requested
	var expected := String(requested).to_lower()
	for available: StringName in _animation_player.get_animation_list():
		if String(available).to_lower() == expected:
			return available
	if expected == "walk_loop":
		for available: StringName in _animation_player.get_animation_list():
			if String(available).to_lower() == "walk":
				return available
	if expected == "idle_loop":
		for available: StringName in _animation_player.get_animation_list():
			if String(available).to_lower() == "idle":
				return available
	return StringName()


func _prepare_animation(clip_name: StringName) -> StringName:
	var source_animation := _animation_player.get_animation(clip_name)
	if source_animation == null:
		return clip_name
	var skeleton := _animation_player.get_parent().find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return clip_name
	var animation_root := _animation_player.get_parent()
	var skeleton_path := animation_root.get_path_to(skeleton)
	var source_id := source_animation.resource_path if not source_animation.resource_path.is_empty() else str(source_animation.get_instance_id())
	var cache_key := "%s|%s|%s" % [source_id, String(clip_name), String(skeleton_path)]
	var repaired_animation: Animation
	if _repaired_animation_cache.has(cache_key):
		var cached: Variant = _repaired_animation_cache[cache_key]
		if cached == null:
			return clip_name
		repaired_animation = cached as Animation
	else:
		repaired_animation = source_animation.duplicate() as Animation
		if repaired_animation == null:
			return clip_name
		var repaired_track_count := 0
		for track_index in range(repaired_animation.get_track_count()):
			var track_path := repaired_animation.track_get_path(track_index)
			if track_path.get_subname_count() == 0:
				continue
			var track_node_path := NodePath(track_path.get_concatenated_names())
			if animation_root.get_node_or_null(track_node_path) != null:
				continue
			var repaired_path := NodePath(
				"%s:%s" % [skeleton_path, track_path.get_concatenated_subnames()]
			)
			repaired_animation.track_set_path(track_index, repaired_path)
			repaired_track_count += 1
		if repaired_track_count == 0:
			_repaired_animation_cache[cache_key] = null
			return clip_name
		_repaired_animation_cache[cache_key] = repaired_animation
	var library := _animation_player.get_animation_library(&"")
	if library == null:
		library = AnimationLibrary.new()
	var repaired_name := StringName("%s_runtime" % clip_name)
	if not library.has_animation(repaired_name):
		library.add_animation(repaired_name, repaired_animation)
	if _animation_player.get_animation_library(&"") == null:
		_animation_player.add_animation_library(&"", library)
	return repaired_name


func _patrol_point(corner: int) -> Vector3:
	match corner:
		0:
			return Vector3(patrol_min.x, position.y, patrol_min.z)
		1:
			return Vector3(patrol_max.x, position.y, patrol_min.z)
		2:
			return Vector3(patrol_max.x, position.y, patrol_max.z)
		_:
			return Vector3(patrol_min.x, position.y, patrol_max.z)


func apply_weapon_damage(damage: float, body_part: String) -> void:
	if not multiplayer.is_server() or _dead:
		return
	_health = _injuries.damage_health(_health, damage, body_part, false)
	if _health <= 0.0:
		_die()


func apply_fatal_blast() -> void:
	apply_weapon_damage(_health, "blast")


func keep_ragdoll_in_cabin(vehicle: StreetCar) -> void:
	_ragdoll.cabin_vehicle = vehicle


func apply_vehicle_impact(damage: float, launch: Vector3, source: StreetCar = null) -> void:
	if not multiplayer.is_server() or _dead:
		return
	apply_weapon_damage(damage, "collision")
	if _dead:
		_ragdoll.tumble(launch, source)
		return
	if _knocked_out:
		return
	_knocked_out = true
	if _eye_motion != null:
		_eye_motion.overlay_enabled = false
	_animation_player.pause()
	_disable_standing_collision()
	var wrapper := get_parent() as CharacterBody3D
	if wrapper != null:
		wrapper.collision_layer = 0
		wrapper.collision_mask = 0
	_ragdoll.tumble(launch, source)
	_recover_vehicle_fall(_reset_generation, 2.1)


func _recover_vehicle_fall(generation: int, delay: float) -> void:
	await get_tree().create_timer(delay, false, true).timeout
	if not is_inside_tree() or generation != _reset_generation or _dead or not _ragdoll.is_active():
		return
	var wrapper := get_parent() as CharacterBody3D
	var standing_root: Node3D = self
	if wrapper != null:
		standing_root = wrapper
	var feet := _ragdoll.recovery_position(standing_root)
	if not feet.is_finite():
		_recover_vehicle_fall(generation, 0.4)
		return
	var remaining_health := _health
	standing_root.global_position = feet
	standing_root.force_update_transform()
	recover()
	_health = remaining_health
	standing_root.reset_physics_interpolation()
	if wrapper != null:
		wrapper.velocity = Vector3.ZERO
		wrapper.collision_layer = 1
		wrapper.collision_mask = 13


func _die() -> void:
	if _dead:
		return
	_dead = true
	_injuries.stop_bleeding()
	died.emit()
	if _eye_motion != null:
		_eye_motion.overlay_enabled = false
	if _fall_tween != null and _fall_tween.is_valid():
		_fall_tween.kill()
	var animation_player := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player != null:
		animation_player.pause()
	_disable_standing_collision()
	_ragdoll.start.call_deferred()


func knockout(duration: float = -1.0) -> void:
	if _dead or _knocked_out:
		return
	_knocked_out = true
	if _eye_motion != null:
		_eye_motion.overlay_enabled = false
	var animation_player := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player != null:
		animation_player.stop()
	_disable_standing_collision()
	_animate_fall()
	if duration > 0.0:
		var generation := _reset_generation
		get_tree().create_timer(duration).timeout.connect(func() -> void:
			if generation == _reset_generation and not _dead:
				recover()
		)


func recover() -> void:
	_injuries.clear()
	if _eye_motion != null:
		_eye_motion.overlay_enabled = false
	if _ragdoll != null:
		_ragdoll.stop()
	_dead = false
	_knocked_out = false
	_health = maximum_health
	_enable_standing_collision()
	var visual := _find_visual()
	if visual != null:
		if _fall_tween != null and _fall_tween.is_valid():
			_fall_tween.kill()
		_fall_tween = create_tween()
		_fall_tween.set_parallel()
		_fall_tween.tween_property(visual, "rotation_degrees:x", 0.0, 0.45)
	var animation_player := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player != null and animation_player.has_animation(animation_name):
		animation_player.play(animation_name)


func reset_for_round(authored_transform: Transform3D) -> void:
	_flash_remaining = 0.0
	_injuries.clear()
	if _ragdoll != null:
		_ragdoll.stop()
	_reset_generation += 1
	var hitboxes := get_node_or_null("DamageHitboxes") as HumanoidHitboxController
	if hitboxes != null:
		hitboxes.clear_injury_effects()
	if _fall_tween != null and _fall_tween.is_valid():
		_fall_tween.kill()
	_dead = false
	_knocked_out = false
	_health = maximum_health
	var armor := get_node_or_null("Armor") as CombatArmor
	if armor != null:
		armor.reset()
	global_transform = authored_transform
	_patrol_corner = 0
	_patrol_target = _patrol_point(_patrol_corner)
	_enable_standing_collision()
	var visual := _find_visual()
	if visual != null:
		visual.rotation = Vector3.ZERO
	if _animation_player != null:
		var initial_animation := patrol_animation if patrol_enabled else animation_name
		if _patrol_animation_resolved == StringName():
			_patrol_animation_resolved = _resolve_animation(initial_animation)
		if _patrol_animation_resolved != StringName():
			_animation_player.stop()
			_animation_player.play(_patrol_animation_resolved)
			_animation_player.advance(0.0)
	if _eye_motion != null:
		_eye_motion.overlay_enabled = _animation_player != null and String(_animation_player.current_animation).begins_with("Walk")


func _disable_standing_collision() -> void:
	var collision_body := get_node_or_null("CollisionBody") as CollisionObject3D
	if collision_body != null:
		collision_body.set_deferred("collision_layer", 0)
		collision_body.set_deferred("collision_mask", 0)


func _enable_standing_collision() -> void:
	var collision_body := get_node_or_null("CollisionBody") as CollisionObject3D
	if collision_body != null:
		collision_body.set_deferred("collision_layer", 1)
		collision_body.set_deferred("collision_mask", 1)


func _animate_fall() -> void:
	var visual := _find_visual()
	if visual != null:
		if _fall_tween != null and _fall_tween.is_valid():
			_fall_tween.kill()
		_fall_tween = create_tween()
		_fall_tween.set_parallel()
		_fall_tween.tween_property(visual, "rotation_degrees:x", -78.0, 0.45)


func apply_grenade_flash(strength: float) -> void:
	if not multiplayer.is_server() or _dead or _knocked_out:
		return
	_flash_remaining = maxf(_flash_remaining, strength * 3.6)


func is_flash_blind() -> bool:
	return _flash_remaining > 0.0


func is_dead() -> bool:
	return _dead


func is_knocked_out() -> bool:
	return _knocked_out


func get_health() -> float:
	return _health


func _find_visual() -> Node3D:
	for child: Node in get_children():
		if child is Node3D and not (child is CollisionObject3D) and child.name != "DamageHitboxes":
			return child as Node3D
	return null
