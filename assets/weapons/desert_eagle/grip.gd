extends RefCounted
## CoolGuy standing pose and weapon mount from Desert_Eagle_free_pose.blend.

const LOCOMOTION := preload("res://assets/weapons/desert_eagle/standing_pose.tres")
const WEAPON_IN_HAND := Transform3D(
	Vector3(0.9023955, -0.2899570, 0.3187563),
	Vector3(-0.3467143, -0.0493299, 0.9366719),
	Vector3(-0.2558705, -0.9557676, -0.1450473),
	Vector3(-0.0124178, 0.0787649, -0.0199703))

static var _local_poses := _read_local_poses()


static func bone_pose(bone_name: StringName) -> Transform3D:
	return _local_poses[bone_name]


static func _read_local_poses() -> Dictionary[StringName, Transform3D]:
	var idle := LOCOMOTION.get_animation(&"Idle")
	var poses: Dictionary[StringName, Transform3D] = {}
	for track in idle.get_track_count():
		if idle.track_get_type(track) != Animation.TYPE_POSITION_3D:
			continue
		var path := idle.track_get_path(track)
		var rotation_track := idle.find_track(path, Animation.TYPE_ROTATION_3D)
		var scale_track := idle.find_track(path, Animation.TYPE_SCALE_3D)
		var position: Vector3 = idle.track_get_key_value(track, 0)
		var rotation: Quaternion = idle.track_get_key_value(rotation_track, 0)
		var scale: Vector3 = idle.track_get_key_value(scale_track, 0) if scale_track >= 0 else Vector3.ONE
		poses[path.get_subname(0)] = Transform3D(Basis(rotation).scaled_local(scale), position)
	return poses
