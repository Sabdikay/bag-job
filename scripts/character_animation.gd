extends Node3D
## Plays an animation from an imported character GLB without changing its library.

@export var animation_name: StringName = &"Idle"
@export var maximum_health: float = 100.0

var _health: float
var _dead: bool = false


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
	var collision_body := get_node_or_null("CollisionBody") as CollisionObject3D
	if collision_body != null:
		collision_body.set_deferred("collision_layer", 0)
	var hitboxes := get_node_or_null("DamageHitboxes")
	if hitboxes != null:
		for hitbox: Node in hitboxes.get_children():
			(hitbox as CollisionObject3D).set_deferred("collision_layer", 0)
	var animation_player := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player != null:
		var death_animation := _find_animation(animation_player, [&"death", &"Death", &"fall", &"Fall"])
		if death_animation != StringName():
			animation_player.play(death_animation)
	var visual := _find_visual()
	if visual != null:
		var tween := create_tween()
		tween.set_parallel()
		tween.tween_property(visual, "rotation_degrees:x", -78.0, 0.45)
		tween.tween_property(visual, "position:y", -0.45, 0.45)


func _find_animation(animation_player: AnimationPlayer, candidates: Array[StringName]) -> StringName:
	for candidate: StringName in candidates:
		if animation_player.has_animation(candidate):
			return candidate
	for available: StringName in animation_player.get_animation_list():
		for candidate: StringName in candidates:
			if String(available).to_lower() == String(candidate).to_lower():
				return available
	return StringName()


func _find_visual() -> Node3D:
	for child: Node in get_children():
		if child is Node3D and not (child is CollisionObject3D) and child.name != "DamageHitboxes":
			return child as Node3D
	return null
