class_name StreetCarDriverPose
extends SkeletonModifier3D
## Fits a seated model to the sedan's wheel, using that model's bone lengths.

const NORMAL_GRIP_ANGLE := deg_to_rad(-12.0)
const CRUISE_GRIP_ANGLE := deg_to_rad(24.0)
const REVERSE_GRIP_ANGLE := deg_to_rad(52.0)

var visuals: StreetCarVisuals
var seated_weight := 1.0
var procedural_seat := true
var authored_seat_motion := false
var driving_clip := &"Drive"
var _wheel_weights := Vector2.ONE
var _wheel_angles := Vector2(NORMAL_GRIP_ANGLE, NORMAL_GRIP_ANGLE)
var _arms: Array[Vector3i] = []
var _legs: Array[Vector3i] = []
var _fingers: Array[int] = []
var _finger_rest: Array[Quaternion] = []
var _hips := -1
var _rest_hips: Vector3


func _ready() -> void:
	var skeleton := get_skeleton()
	for side: String in ["Left", "Right"]:
		_arms.append(_chain(skeleton, side, "UpperArm", "LowerArm", "Hand"))
		_legs.append(_chain(skeleton, side, "UpperLeg", "LowerLeg", "Foot"))
	_hips = skeleton.find_bone("Hips")
	if _hips >= 0:
		_rest_hips = skeleton.get_bone_pose_position(_hips)
	for index: int in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(index)
		if bone_name.contains("Index") or bone_name.contains("Middle") or bone_name.contains("Ring") or bone_name.contains("Little") or bone_name.contains("Pinky"):
			if bone_name.ends_with("Proximal") or bone_name.ends_with("Intermediate") or bone_name.ends_with("Distal"):
				_fingers.append(index)
				_finger_rest.append(skeleton.get_bone_pose_rotation(index))


func _chain(skeleton: Skeleton3D, side: String, upper: String, lower: String, end: String) -> Vector3i:
	return Vector3i(skeleton.find_bone(side + upper), skeleton.find_bone(side + lower), skeleton.find_bone(side + end))


func _process_modification_with_delta(delta: float) -> void:
	if not is_instance_valid(visuals):
		return
	var sk := get_skeleton()
	var seat_to_skeleton := sk.global_transform.affine_inverse() * visuals.seat.global_transform
	if procedural_seat and _hips >= 0:
		var hips := sk.get_bone_global_pose(_hips)
		hips.origin = seat_to_skeleton * Vector3(0.0, 0.405, -0.13)
		if not authored_seat_motion:
			sk.set_bone_pose_position(_hips, _rest_hips)
		var standing_hips := sk.get_bone_global_pose(_hips)
		sk.set_bone_global_pose(_hips, standing_hips.interpolate_with(hips, seated_weight))
		for i: int in _legs.size():
			var side := 1.0 if i == 0 else -1.0
			var foot_target := seat_to_skeleton * Vector3(side * 0.13, -0.09, 0.47)
			_solve(sk, _legs[i], foot_target, seat_to_skeleton.basis * Vector3(0, 0.4, 1), seated_weight)
	for i: int in _arms.size():
		var side := 1.0 if i == 0 else -1.0
		var release := (driving_clip == &"DriveCruise" and i == 0) or (driving_clip == &"Reverse" and i == 1)
		_wheel_weights[i] = move_toward(_wheel_weights[i], 0.0 if release else 1.0, delta * 6.0)
		var grip_weight := seated_weight * _wheel_weights[i]
		var angle := NORMAL_GRIP_ANGLE
		if driving_clip == &"DriveCruise" and i == 1:
			angle = CRUISE_GRIP_ANGLE
		elif driving_clip == &"Reverse" and i == 0:
			angle = REVERSE_GRIP_ANGLE
		_wheel_angles[i] = move_toward(_wheel_angles[i], angle, delta * 6.0)
		var grip := sk.global_transform.affine_inverse() * visuals.wheel_grip(side, _wheel_angles[i])
		_solve(sk, _arms[i], grip.origin, seat_to_skeleton.basis * Vector3(side * 0.62, -1.0, -0.44), grip_weight)
		if _arms[i].z < 0:
			continue
		var wrist := sk.get_bone_global_pose(_arms[i].z)
		var palm := (-grip.basis.y * 0.74 - grip.basis.z * 0.43).normalized()
		var across := grip.basis.x * side
		across = (across - palm * across.dot(palm)).normalized()
		var target := Basis(across, palm, across.cross(palm))
		wrist.basis = wrist.basis.orthonormalized().slerp(target, grip_weight)
		sk.set_bone_global_pose(_arms[i].z, wrist)
	for i: int in _fingers.size():
		var finger := _fingers[i]
		var side := 0 if sk.get_bone_name(finger).begins_with("Left") else 1
		var curl := _finger_rest[i] * Quaternion(Vector3.RIGHT, 0.86 * seated_weight)
		sk.set_bone_pose_rotation(finger, sk.get_bone_pose_rotation(finger).slerp(curl, _wheel_weights[side]))


func _solve(sk: Skeleton3D, chain: Vector3i, target: Vector3, pole: Vector3, weight: float) -> void:
	if chain.x < 0 or chain.y < 0 or chain.z < 0:
		return
	var upper := sk.get_bone_global_pose(chain.x)
	var lower := sk.get_bone_global_pose(chain.y)
	var end := sk.get_bone_global_pose(chain.z)
	var shoulder := upper.origin
	var upper_length := shoulder.distance_to(lower.origin)
	var lower_length := lower.origin.distance_to(end.origin)
	var toward := (target - shoulder).normalized()
	var reach := clampf(shoulder.distance_to(target), absf(upper_length - lower_length) + 0.001, (upper_length + lower_length) * 0.995)
	if toward.is_zero_approx() or reach <= 0.001:
		return
	var along := (upper_length * upper_length - lower_length * lower_length + reach * reach) / (2.0 * reach)
	var bend := (pole - toward * pole.dot(toward)).normalized()
	var elbow := shoulder + toward * along + bend * sqrt(maxf(0.0, upper_length * upper_length - along * along))
	var upper_turn := Quaternion((lower.origin - shoulder).normalized(), (elbow - shoulder).normalized())
	upper.basis = Basis(Quaternion.IDENTITY.slerp(upper_turn, weight)) * upper.basis
	sk.set_bone_global_pose(chain.x, upper)
	lower = sk.get_bone_global_pose(chain.y)
	end = sk.get_bone_global_pose(chain.z)
	var lower_turn := Quaternion((end.origin - lower.origin).normalized(), (shoulder + toward * reach - lower.origin).normalized())
	lower.basis = Basis(Quaternion.IDENTITY.slerp(lower_turn, weight)) * lower.basis
	sk.set_bone_global_pose(chain.y, lower)


static func attach(car: StreetCar, character: Node3D) -> StreetCarDriverPose:
	car.visuals.seat.add_child(character)
	var pose := StreetCarDriverPose.new()
	pose.visuals = car.visuals
	pose.authored_seat_motion = character is PlayerAvatarVisual and (character as PlayerAvatarVisual).uses_authored_seat_motion()
	var animation := character.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation != null and animation.has_animation(&"SitDown"):
		animation.play(&"SitDown")
		animation.seek(animation.get_animation(&"SitDown").length, true)
		animation.pause()
		pose.procedural_seat = false
		character.position.z = 0.255
	var skeleton := character.find_child("Skeleton3D", true, false) as Skeleton3D
	skeleton.add_child(pose)
	return pose
