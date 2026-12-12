extends Node3D
## Applies the stage pose to each display model when the Safehouse loads.

const DISPLAY_LIGHT_LAYER := 1 << 16
# Rest-relative arm rotations from the patrolman's belt-rest idle.
const BELT_POSE: Dictionary[StringName, Quaternion] = {
	&"LeftUpperArm": Quaternion(0.20730, 0.33701, -0.42566, 0.81380),
	&"LeftLowerArm": Quaternion(0.69035, -0.21290, -0.24048, 0.64827),
	&"LeftHand": Quaternion(-0.46262, 0.31652, -0.21450, 0.79987),
	&"RightUpperArm": Quaternion(0.24241, -0.36497, 0.38123, 0.81406),
	&"RightLowerArm": Quaternion(0.62781, -0.37017, -0.39518, 0.55916),
	&"RightHand": Quaternion(-0.23584, 0.41849, 0.42351, 0.76804),
}


func _ready() -> void:
	for model: Node3D in $Crew.get_children():
		_pose_model(model)
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.layers |= DISPLAY_LIGHT_LAYER


func _pose_model(model: Node3D) -> void:
	var animator := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	animator.play(&"Idle")
	animator.seek(0.0, true)
	animator.pause()
	var rig := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var waist_raise := model is HeistRobberVisual
	for bone_name: StringName in BELT_POSE:
		var bone := rig.find_bone(bone_name)
		var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		var pose := BELT_POSE[bone_name]
		if waist_raise and (bone_name == &"LeftUpperArm" or bone_name == &"RightUpperArm"):
			var side := 1.0 if bone_name == &"LeftUpperArm" else -1.0
			pose = Quaternion.from_euler(Vector3(-0.07, 0.0, side * 0.08)) * pose
		rig.set_bone_pose_rotation(bone, (rest * pose).normalized())
