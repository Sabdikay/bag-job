extends SceneTree
## Lightweight import and scene-contract check for the isolated asset lab.

const LAB_PATH := "res://scenes/tools/asset_lab.tscn"
const EXPECTED_CLIPS: Array[StringName] = [
	&"idle", &"walk", &"run", &"jump", &"fall",
	&"wave", &"cheer", &"dance", &"punch", &"death",
]


func _init() -> void:
	var failures: Array[String] = []
	var packed_lab: PackedScene = load(LAB_PATH) as PackedScene
	if packed_lab == null:
		failures.append("Could not load %s" % LAB_PATH)
		_finish(failures)
		return

	var lab: Node = packed_lab.instantiate()
	root.add_child(lab)
	var characters: Node = lab.get_node_or_null("Characters")
	var props: Node = lab.get_node_or_null("Props")
	if characters == null or characters.get_child_count() != 8:
		failures.append("Expected exactly 8 characters")
	else:
		for character: Node in characters.get_children():
			_check_character(character, failures)
	if props == null or props.get_child_count() != 6:
		failures.append("Expected exactly 6 props")

	lab.queue_free()
	_finish(failures)


func _check_character(character: Node, failures: Array[String]) -> void:
	var animation_player := character.find_child(
		"AnimationPlayer", true, false
	) as AnimationPlayer
	if animation_player == null:
		failures.append("%s has no AnimationPlayer" % character.name)
		return
	for clip: StringName in EXPECTED_CLIPS:
		if not animation_player.has_animation(clip):
			failures.append("%s is missing animation '%s'" % [character.name, clip])


func _finish(failures: Array[String]) -> void:
	if failures.is_empty():
		print("Asset lab smoke test passed")
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	quit(1)
