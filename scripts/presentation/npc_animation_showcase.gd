extends "res://scripts/character_animation.gd"
## Reusable cast actor with access to every imported clip.

var preview_clips: Array[StringName] = []
var _preview_index: int = 0


func _ready() -> void:
	super._ready()
	if _animation_player == null:
		return
	preview_clips.append(&"Idle")
	for clip: StringName in _animation_player.get_animation_list():
		if clip != &"Idle" and clip != &"RESET" and not String(clip).ends_with("_runtime"):
			preview_clips.append(clip)
	_animation_player.animation_finished.connect(_on_preview_finished)


func next_animation() -> bool:
	if not multiplayer.is_server() or _dead or _knocked_out or preview_clips.is_empty():
		return false
	_preview_index = (_preview_index + 1) % preview_clips.size()
	return play_animation(preview_clips[_preview_index])


func play_animation(clip: StringName) -> bool:
	if _dead or _knocked_out or not preview_clips.has(clip):
		return false
	var resolved := _prepare_animation(clip)
	_animation_player.play(resolved, 0.15)
	return true


func animation_prompt() -> String:
	if _dead or _knocked_out or preview_clips.is_empty():
		return ""
	return "E — %s: %s" % [name, preview_clips[(_preview_index + 1) % preview_clips.size()]]


func _on_preview_finished(_clip: StringName) -> void:
	if not _dead and not _knocked_out:
		_animation_player.play(_prepare_animation(&"Idle"), 0.15)


func reset_for_round(authored_transform: Transform3D) -> void:
	_preview_index = 0
	super.reset_for_round(authored_transform)
