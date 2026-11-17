class_name NPCEyeMotion
extends SkeletonModifier3D
## Layer the imported Idle eye keys over Walk's static eye keys.

var overlay_enabled: bool = false
var _clip: Animation
var _tracks: Dictionary = {}
var _phase: float = 0.0


func setup(animation_player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	_clip = animation_player.get_animation(&"Idle")
	if _clip == null:
		return
	for track: int in _clip.get_track_count():
		if _clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var path: NodePath = _clip.track_get_path(track)
		for bone_name: String in ["LeftEye", "RightEye"]:
			if path.get_concatenated_subnames() == bone_name:
				var bone_index: int = skeleton.find_bone(bone_name)
				if bone_index >= 0 and _clip.track_get_key_count(track) > 1:
					_tracks[bone_index] = track


func _process(delta: float) -> void:
	if overlay_enabled and _clip != null:
		_phase = fposmod(_phase + delta, _clip.length)


func _process_modification() -> void:
	if not overlay_enabled or _clip == null:
		return
	var skeleton := get_skeleton()
	for bone_index: int in _tracks:
		skeleton.set_bone_pose_rotation(bone_index, _clip.rotation_track_interpolate(_tracks[bone_index], _phase))
