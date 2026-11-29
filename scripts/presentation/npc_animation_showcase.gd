extends "res://scripts/character_animation.gd"
## Reusable cast actor with access to every imported clip.

var preview_clips: Array[StringName] = []
var _preview_index: int = 0
var _preview_active: bool = false
var _radio: Node3D


func _ready() -> void:
	super._ready()
	if _animation_player == null:
		return
	preview_clips.append(&"Idle")
	for clip: StringName in _animation_player.get_animation_list():
		if clip != &"Idle" and clip != &"RESET" and not String(clip).ends_with("_runtime"):
			preview_clips.append(clip)
	_animation_player.animation_finished.connect(_on_preview_finished)
	_preview_index = -1 if patrol_enabled else 0
	_radio = find_child("Prop_Radio", true, false) as Node3D
	_update_radio()


func _process(delta: float) -> void:
	# A preview holds position so the patrol cannot overwrite gestures each frame.
	var patrol := patrol_enabled
	if _preview_active:
		patrol_enabled = false
	super._process(delta)
	patrol_enabled = patrol
	_update_radio()


func _update_radio() -> void:
	if _radio != null and _animation_player != null:
		var clip := String(_animation_player.current_animation).trim_suffix("_runtime")
		_radio.visible = clip in ["IdleRadio", "WalkRadio", "RadioTalk"]


func next_animation() -> bool:
	if not multiplayer.is_server() or _dead or _knocked_out or preview_clips.is_empty():
		return false
	if patrol_enabled and _preview_active and _preview_index == preview_clips.size() - 1:
		resume_patrol()
		_preview_index = -1
		return true
	_preview_index = (_preview_index + 1) % preview_clips.size()
	return play_animation(preview_clips[_preview_index])


func play_animation(clip: StringName) -> bool:
	if _dead or _knocked_out or not preview_clips.has(clip):
		return false
	var resolved := _prepare_animation(clip)
	_preview_active = true
	_preview_index = preview_clips.find(clip)
	_animation_player.play(resolved, 0.15)
	_update_radio()
	return true


func animation_prompt() -> String:
	if _dead or _knocked_out or preview_clips.is_empty():
		return ""
	if patrol_enabled and _preview_active and _preview_index == preview_clips.size() - 1:
		return "E — %s: Resume patrol" % name
	return "E — %s: %s" % [name, preview_clips[(_preview_index + 1) % preview_clips.size()]]


func _on_preview_finished(_clip: StringName) -> void:
	if _preview_active and not _dead and not _knocked_out:
		if patrol_enabled:
			resume_patrol()
		else:
			_animation_player.play(_prepare_animation(&"Idle"), 0.15)
		_update_radio()


func resume_patrol() -> void:
	_preview_active = false
	_animation_player.play(_patrol_animation_resolved, 0.15)
	_update_radio()


func reset_for_round(authored_transform: Transform3D) -> void:
	_preview_active = false
	_preview_index = -1 if patrol_enabled else 0
	super.reset_for_round(authored_transform)
	_update_radio()
