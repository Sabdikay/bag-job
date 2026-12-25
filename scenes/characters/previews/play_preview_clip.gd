extends Node3D
## Animate the isolated model preview, without adding behavior to the reusable character.

@export var character: Node3D
@export var clip: StringName

func _ready() -> void:
	var player := character.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player and player.has_animation(clip):
		player.play(clip)
