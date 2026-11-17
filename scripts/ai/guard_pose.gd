extends PistolBodyAim
## Godot 4.4 callback adapter plus a blended, bone-driven combat crouch.
var crouch_weight: float = 0.0

func _process_modification() -> void:
	_apply_guard_pose(0.0)

func _process_modification_with_delta(delta: float) -> void:
	_apply_guard_pose(delta)

func _apply_guard_pose(delta: float) -> void:
	var persona := get_skeleton().get_parent()
	while persona != null and not persona.has_method("is_dead"):
		persona = persona.get_parent()
	if persona != null and persona.call("is_dead"):
		return
	var skeleton := get_skeleton()
	var hips := skeleton.find_bone("Hips")
	if hips >= 0 and crouch_weight > 0.001:
		var targets: Dictionary = {}
		for side: String in ["Left", "Right"]:
			var foot := skeleton.find_bone(side + "Foot")
			if foot >= 0:
				targets[side] = skeleton.get_bone_global_pose(foot)
		var pelvis := skeleton.get_bone_global_pose(hips)
		pelvis.origin.y -= 0.32 * crouch_weight
		skeleton.set_bone_global_pose(hips, pelvis)
		for side: String in targets:
			_solve_leg(skeleton, side, targets[side])
	super._process_modification_with_delta(delta)

func _solve_leg(skeleton: Skeleton3D, side: String, goal: Transform3D) -> void:
	var upper_idx := skeleton.find_bone(side + "UpperLeg")
	var lower_idx := skeleton.find_bone(side + "LowerLeg")
	var foot_idx := skeleton.find_bone(side + "Foot")
	if upper_idx < 0 or lower_idx < 0 or foot_idx < 0:
		return
	var upper := skeleton.get_bone_global_pose(upper_idx)
	var lower := skeleton.get_bone_global_pose(lower_idx)
	var foot := skeleton.get_bone_global_pose(foot_idx)
	var thigh := upper.origin.distance_to(lower.origin)
	var shin := lower.origin.distance_to(foot.origin)
	var axis := (goal.origin - upper.origin).normalized()
	var distance := clampf(upper.origin.distance_to(goal.origin), absf(thigh - shin) + 0.0001, thigh + shin - 0.0001)
	var forward := skeleton.global_basis.inverse() * (get_parent().get_parent() as Node3D).global_basis.z
	var pole := forward - axis * forward.dot(axis)
	if pole.length_squared() < 0.0001:
		pole = Vector3.FORWARD.cross(axis)
	pole = pole.normalized()
	var along := (thigh * thigh - shin * shin + distance * distance) / (2.0 * distance)
	var knee := upper.origin + axis * along + pole * sqrt(maxf(0.0, thigh * thigh - along * along))
	upper.basis = Basis(Quaternion((lower.origin - upper.origin).normalized(), (knee - upper.origin).normalized())) * upper.basis
	skeleton.set_bone_global_pose(upper_idx, upper)
	lower = skeleton.get_bone_global_pose(lower_idx)
	foot = skeleton.get_bone_global_pose(foot_idx)
	var endpoint := upper.origin + axis * distance
	lower.basis = Basis(Quaternion((foot.origin - lower.origin).normalized(), (endpoint - lower.origin).normalized())) * lower.basis
	skeleton.set_bone_global_pose(lower_idx, lower)
	foot = skeleton.get_bone_global_pose(foot_idx)
	foot.basis = goal.basis
	skeleton.set_bone_global_pose(foot_idx, foot)
