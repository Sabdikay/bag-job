@tool
extends Node3D
## Freeze the pistol in its authored idle pose, hiding its animated flash/casing.
## Preview the imported materials directly, without gameplay or weapon scripts.


func _ready() -> void:
	var animation_player: AnimationPlayer = $ModelSlots/Prop.find_child(
		"AnimationPlayer", true, false
	) as AnimationPlayer
	if animation_player != null and animation_player.has_animation(&"Idle"):
		animation_player.play(&"Idle")
		animation_player.advance(0.0)
		animation_player.pause()
