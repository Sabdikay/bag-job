extends Node3D
## Isolated viewer for evaluating third-party character and prop assets.

const CLIP_ORDER: Array[StringName] = [
	&"idle", &"walk", &"run", &"jump", &"fall",
	&"wave", &"cheer", &"dance", &"punch", &"death",
]
const LOOPING_CLIPS: Array[StringName] = [
	&"idle", &"walk", &"run", &"fall", &"wave", &"cheer", &"dance",
]

@onready var character_root: Node3D = $Characters
@onready var title_label: Label = $UI/Panel/Margin/Content/Title
@onready var info_label: Label = $UI/Panel/Margin/Content/Info

var _characters: Array[Node3D] = []
var _clips: Array[StringName] = []
var _character_index: int = 0
var _clip_index: int = 0
var _animation_player: AnimationPlayer


func _ready() -> void:
	for child: Node in character_root.get_children():
		if child is Node3D:
			_characters.append(child as Node3D)
	_show_character(0)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_LEFT:
			_show_character(_character_index - 1)
		KEY_RIGHT:
			_show_character(_character_index + 1)
		KEY_UP:
			_play_clip(_clip_index + 1)
		KEY_DOWN:
			_play_clip(_clip_index - 1)


func _show_character(index: int) -> void:
	if _characters.is_empty():
		return
	_character_index = wrapi(index, 0, _characters.size())
	for character_index: int in range(_characters.size()):
		_characters[character_index].visible = character_index == _character_index

	_animation_player = _characters[_character_index].find_child(
		"AnimationPlayer", true, false
	) as AnimationPlayer
	_clips.clear()
	if _animation_player != null:
		for clip: StringName in CLIP_ORDER:
			if _animation_player.has_animation(clip):
				_clips.append(clip)
				if clip in LOOPING_CLIPS:
					_animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_clip_index = 0
	_play_clip(_clip_index)


func _play_clip(index: int) -> void:
	if _animation_player == null or _clips.is_empty():
		title_label.text = _characters[_character_index].name
		info_label.text = "No compatible animation clips found"
		return
	_clip_index = wrapi(index, 0, _clips.size())
	_animation_player.play(_clips[_clip_index])
	title_label.text = "%s — %s" % [
		_characters[_character_index].name,
		_clips[_clip_index],
	]
	info_label.text = "Character %d/%d · Clip %d/%d\n←/→ character  ·  ↑/↓ animation" % [
		_character_index + 1,
		_characters.size(),
		_clip_index + 1,
		_clips.size(),
	]
