extends Node3D
## Plays an animation from an imported character GLB without changing its library.

@export var animation_name: StringName = &"Idle"


func _ready() -> void:
	var animation_player := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player == null:
		push_error("Character '%s' has no imported AnimationPlayer." % name)
		return
	if not animation_player.has_animation(animation_name):
		push_error("Character '%s' has no animation '%s'." % [name, animation_name])
		return
	animation_player.play(animation_name)
