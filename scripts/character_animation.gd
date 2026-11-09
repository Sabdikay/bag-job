extends Node3D
## Plays an animation from an imported character GLB without changing its library.

@export var animation_name: StringName = &"Idle"
@export var maximum_health: float = 100.0

var _health: float
var _dead: bool = false
var _knocked_out: bool = false
var _fall_tween: Tween


func _ready() -> void:
	_health = maximum_health
	var animation_player := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player == null:
		push_error("Character '%s' has no imported AnimationPlayer." % name)
		return
	if not animation_player.has_animation(animation_name):
		push_error("Character '%s' has no animation '%s'." % [name, animation_name])
		return
	animation_player.play(animation_name)


func apply_weapon_damage(damage: float, _body_part: String) -> void:
	if not multiplayer.is_server() or _dead:
		return
	_health = maxf(_health - damage, 0.0)
	if _health <= 0.0:
		_die()


func _die() -> void:
	if _dead:
		return
	_dead = true
	var animation_player := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player != null:
		animation_player.stop()
	_disable_standing_collision()
	_animate_fall()


func knockout(duration: float = -1.0) -> void:
	if _dead or _knocked_out:
		return
	_knocked_out = true
	var animation_player := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player != null:
		animation_player.stop()
	_disable_standing_collision()
	_animate_fall()
	if duration > 0.0:
		get_tree().create_timer(duration).timeout.connect(recover)


func recover() -> void:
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
