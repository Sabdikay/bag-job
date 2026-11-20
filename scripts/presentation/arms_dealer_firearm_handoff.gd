extends RefCounted
## Builds a shop-only clip from the dealer's authored crouch and offer poses.

const PICKUP := 0.63
const LIFT := 0.87
const OFFER := 1.43
const RELEASE := 1.77
const DURATION := 2.27
const BAKE_FPS := 30.0
const WRIST_TO_WEAPON := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
const OFFER_WEAPON_BASIS := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
const PALM_CENTER := Vector3(-0.029, 0.062, 0.0)


static func grip_transform(kind: PistolWeapon.Kind, model_scale: float) -> Transform3D:
	var grip := Vector3(0.0, -0.027, 0.022) if kind == PistolWeapon.Kind.AR15 else Vector3(0.0, -0.019, 0.003)
	var weapon_basis := WRIST_TO_WEAPON.scaled(Vector3.ONE * model_scale)
	return Transform3D(weapon_basis, PALM_CENTER - weapon_basis * grip)


static func bake(
	rig: Skeleton3D, animator: AnimationPlayer, case_transform: Transform3D,
	held_transform: Transform3D, kind: PistolWeapon.Kind
) -> Animation:
	var skeleton_path := animator.get_node(animator.root_node).get_path_to(rig)
	var idle := _sample(rig, animator.get_animation(&"ShopIdle"), 0.0)
	var crouch := _sample(rig, animator.get_animation(&"SetUpShop"), 3.2)
	var offer := _sample(rig, animator.get_animation(&"HandOver"), 2.3)
	var idle_globals := _global_poses(rig, idle)
	var crouch_globals := _global_poses(rig, crouch)
	var offer_globals := _global_poses(rig, offer)
	var case_bone := rig.find_bone(&"GuitarCase")
	var lid := rig.find_bone(&"CaseLid")
	var strap := rig.find_bone(&"CaseStrap")
	var case_pose := idle_globals[case_bone]
	var hips := rig.find_bone(&"Hips")
	var spine := rig.find_bone(&"Spine")
	var upper_arm := rig.find_bone(&"RightUpperArm")
	var forearm := rig.find_bone(&"RightLowerArm")
	var wrist := rig.find_bone(&"RightHand")
	var support_arm := rig.find_bone(&"LeftUpperArm")
	var support_forearm := rig.find_bone(&"LeftLowerArm")
	var support_wrist := rig.find_bone(&"LeftHand")
	var left_thigh := rig.find_bone(&"LeftUpperLeg")
	var right_thigh := rig.find_bone(&"RightUpperLeg")
	var left_shin := rig.find_bone(&"LeftLowerLeg")
	var right_shin := rig.find_bone(&"RightLowerLeg")
	var left_foot := rig.find_bone(&"LeftFoot")
	var right_foot := rig.find_bone(&"RightFoot")
	var pickup_wrist := case_pose * case_transform * held_transform.affine_inverse()
	var pickup_shift := Vector3(-0.115, -0.15, 0.195) if kind == PistolWeapon.Kind.PISTOL else Vector3(0.0, -0.12, 0.17)
	var lifted_wrist := pickup_wrist.translated(Vector3(0.0, 0.17, -0.035))
	var offered_basis := OFFER_WEAPON_BASIS
	offered_basis = offered_basis.rotated(Vector3.BACK, 0.16)
	var offered_wrist := Transform3D(offered_basis * WRIST_TO_WEAPON.inverse(), offer_globals[wrist].origin)
	var animation := Animation.new()
	animation.length = DURATION
	var position_tracks: Array[int] = []
	var rotation_tracks: Array[int] = []
	var finger_bones: Array[int] = []
	var support_fingers: Array[int] = []
	for joint: String in PistolHands.FINGER_JOINTS:
		finger_bones.append(rig.find_bone("Right" + joint))
		support_fingers.append(rig.find_bone("Left" + joint))
	for bone: int in rig.get_bone_count():
		var path := NodePath("%s:%s" % [skeleton_path, rig.get_bone_name(bone)])
		position_tracks.append(animation.add_track(Animation.TYPE_POSITION_3D))
		rotation_tracks.append(animation.add_track(Animation.TYPE_ROTATION_3D))
		animation.track_set_path(position_tracks[bone], path)
		animation.track_set_path(rotation_tracks[bone], path)
	crouch[lid] = idle[lid]
	crouch[strap] = idle[strap]
	offer[lid] = idle[lid]
	offer[strap] = idle[strap]
	for frame: int in int(ceilf(DURATION * BAKE_FPS)) + 1:
		var time := minf(DURATION, frame / BAKE_FPS)
		var stand := smoothstep(LIFT, OFFER, time)
		var reach := smoothstep(0.0, PICKUP, time)
		var recover := smoothstep(RELEASE, DURATION, time)
		var lean := reach * (1.0 - stand)
		var extend := smoothstep(OFFER, RELEASE, time) * (1.0 - recover)
		var pose: Array[Transform3D] = []
		for bone: int in rig.get_bone_count():
			var crouching := idle[bone].interpolate_with(crouch[bone], reach)
			pose.append(crouching.interpolate_with(offer[bone], stand).interpolate_with(idle[bone], recover))
		var feet := _global_poses(rig, pose)
		var hip_shift := pickup_shift * lean + Vector3.BACK * (0.03 * extend)
		pose[hips].origin += idle_globals[rig.get_bone_parent(hips)].basis.inverse() * hip_shift
		var hips_basis := _global_poses(rig, pose)[hips].basis
		var lean_axis := hips_basis.inverse() * Vector3.RIGHT
		pose[spine].basis = Basis(lean_axis.normalized(), 0.62 * lean + 0.08 * extend) * pose[spine].basis
		_solve_limb(rig, pose, left_thigh, left_shin, left_foot, feet[left_foot], crouch_globals[left_shin].origin)
		_solve_limb(rig, pose, right_thigh, right_shin, right_foot, feet[right_foot], crouch_globals[right_shin].origin)
		var lift := smoothstep(PICKUP, LIFT, time)
		var target := idle_globals[wrist].interpolate_with(pickup_wrist, reach)
		target = target.interpolate_with(lifted_wrist, lift).interpolate_with(offered_wrist, stand)
		target = target.interpolate_with(idle_globals[wrist], recover)
		target.origin.z += 0.06 * extend
		_solve_limb(rig, pose, upper_arm, forearm, wrist, target, Vector3(-0.34, target.origin.y + 0.12, 0.26))
		var grip_weight := smoothstep(PICKUP - 0.15, PICKUP, time) * (1.0 - recover)
		_pose_fingers(rig, pose, finger_bones, PistolHands.RIGHT_FINGERS, grip_weight)
		var support_weight := smoothstep(0.2, 0.9, stand) * (1.0 - recover)
		if kind == PistolWeapon.Kind.AR15 and support_weight > 0.0:
			var current := _global_poses(rig, pose)
			var rifle := current[wrist] * held_transform
			var support_basis := Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)
			var support_point := rifle * Vector3(0.0, 0.015, -0.34) - support_basis * Vector3(0.022, 0.052, 0.0)
			var support := current[support_wrist].interpolate_with(Transform3D(support_basis, support_point), support_weight)
			_solve_limb(rig, pose, support_arm, support_forearm, support_wrist, support, Vector3(0.34, 0.8, 0.25))
			_pose_fingers(rig, pose, support_fingers, PistolHands.LEFT_FINGERS, support_weight)
		# GuitarCase is parented to the chest. Counter that motion in its local track.
		var case_parent := _global_poses(rig, pose)[rig.get_bone_parent(case_bone)]
		pose[case_bone] = case_parent.affine_inverse() * case_pose
		for bone: int in rig.get_bone_count():
			animation.position_track_insert_key(position_tracks[bone], time, pose[bone].origin)
			animation.rotation_track_insert_key(rotation_tracks[bone], time, pose[bone].basis.get_rotation_quaternion())
	return animation


static func _pose_fingers(
	rig: Skeleton3D, pose: Array[Transform3D], bones: Array[int], curls: Array[Quaternion], weight: float
) -> void:
	for joint: int in bones.size():
		var bone := bones[joint]
		var grip_basis := rig.get_bone_rest(bone).basis * Basis(curls[joint])
		pose[bone].basis = pose[bone].basis.slerp(grip_basis, weight)


static func _sample(rig: Skeleton3D, clip: Animation, time: float) -> Array[Transform3D]:
	var pose: Array[Transform3D] = []
	for bone: int in rig.get_bone_count():
		pose.append(rig.get_bone_rest(bone))
	for track: int in clip.get_track_count():
		var bone := rig.find_bone(clip.track_get_path(track).get_concatenated_subnames())
		if bone < 0:
			continue
		match clip.track_get_type(track):
			Animation.TYPE_POSITION_3D:
				pose[bone].origin = clip.position_track_interpolate(track, time)
			Animation.TYPE_ROTATION_3D:
				pose[bone].basis = Basis(clip.rotation_track_interpolate(track, time))
	return pose


static func _global_poses(rig: Skeleton3D, pose: Array[Transform3D]) -> Array[Transform3D]:
	var globals: Array[Transform3D] = []
	for bone: int in pose.size():
		var parent := rig.get_bone_parent(bone)
		globals.append(pose[bone] if parent < 0 else globals[parent] * pose[bone])
	return globals


static func _solve_limb(
	rig: Skeleton3D, pose: Array[Transform3D], upper: int, lower: int,
	tip: int, target: Transform3D, bend_toward: Vector3
) -> void:
	var globals := _global_poses(rig, pose)
	var first := globals[upper]
	var second := globals[lower]
	var first_length := pose[lower].origin.length()
	var second_length := pose[tip].origin.length()
	# Keep the imported segment lengths, with the knee or elbow facing the supplied pole.
	var axis := first.origin.direction_to(target.origin)
	var distance := clampf(first.origin.distance_to(target.origin), absf(first_length - second_length) + 0.001, first_length + second_length - 0.001)
	var along := (distance * distance + first_length * first_length - second_length * second_length) / (2.0 * distance)
	var elbow_offset := (bend_toward - first.origin).slide(axis).normalized()
	var bend := first.origin + axis * along + elbow_offset * sqrt(maxf(0.0, first_length * first_length - along * along))
	var end := first.origin + axis * distance
	first.basis = Basis(Quaternion(first.origin.direction_to(second.origin), first.origin.direction_to(bend))) * first.basis
	second.basis = Basis(Quaternion(second.origin.direction_to(globals[tip].origin), bend.direction_to(end))) * second.basis
	pose[upper].basis = globals[rig.get_bone_parent(upper)].basis.inverse() * first.basis
	pose[lower].basis = first.basis.inverse() * second.basis
	pose[tip].basis = second.basis.inverse() * target.basis.orthonormalized()
