extends Node
## Cosmetic smoking cycle; the arm reaches the cigar before taking it away.

const CIGAR := preload("res://scenes/objects/smoking_cigar.tscn")
const LOWERED_POSITION := Vector3(-0.30, 1.18, 0.12)
# Separate down/up arcs avoid the robotic look of playing one path backwards.
# Both stay in front of the officer's right shoulder and clear his chest.
const LOWER_CONTROL_1 := Vector3(-0.15, 1.265, 0.19)
const LOWER_CONTROL_2 := Vector3(-0.38, 1.22, 0.19)
const RAISE_CONTROL_1 := Vector3(-0.37, 1.20, 0.18)
const RAISE_CONTROL_2 := Vector3(-0.19, 1.255, 0.17)
const ELBOW_AT_SIDE := Vector3(-0.27, 0.69, -0.09)
const ELBOW_AT_LIPS := Vector3(-0.24, 0.72, 0.27)
const ELBOW_LOWERED := Vector3(-0.26, 0.70, 0.01)
# Officer M_MouthLine is centred 0.062 m above the Head bone.
@export var mouth_position := Vector3(-0.006, 0.062, 0.111)
var _prop: SmokingProp
var _skeleton: Skeleton3D
var _head: BoneAttachment3D
var _target: Node3D
var _grip: SkeletonModifier3D
var _ik: SkeletonIK3D
var _wrist_bone: int
var _clock: float = 0.0
var _lower_weight: float = 0.0
var _exhale: CPUParticles3D
var _was_lowered: bool = false


func _ready() -> void:
	_skeleton = get_parent().find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton == null:
		return
	_head = BoneAttachment3D.new()
	_head.name = "CigarMouth"
	_head.bone_name = &"Head"
	_skeleton.add_child(_head)
	_prop = CIGAR.instantiate() as SmokingProp
	_head.add_child(_prop)
	_prop.position = mouth_position
	_prop.rotation_degrees.x = 100.0
	_prop.set_lit(true)
	_exhale = preload("res://scripts/presentation/smoking_plume.gd").new() as CPUParticles3D
	_exhale.configure(1, SmokingProp._smoke_texture(), true)
	_head.add_child(_exhale)
	_exhale.position = mouth_position + Vector3(0, 0, 0.02)
	_exhale.rotation.y = PI
	_target = Node3D.new()
	_target.name = "SmokingHandTarget"
	get_parent().add_child.call_deferred(_target)
	_ik = SkeletonIK3D.new()
	_ik.root_bone = &"RightUpperArm"
	_ik.tip_bone = &"RightHand"
	_wrist_bone = _skeleton.find_bone(_ik.tip_bone)
	_ik.override_tip_basis = true
	_ik.use_magnet = true
	_ik.magnet = ELBOW_AT_SIDE
	_ik.min_distance = 0.001
	_ik.max_iterations = 24
	_skeleton.add_child(_ik)
	_grip = preload("res://scripts/presentation/smoking_grip.gd").new()
	_skeleton.add_child(_grip)
	_start_ik.call_deferred()


func _start_ik() -> void:
	_ik.target_node = _ik.get_path_to(_target)
	_ik.start()


func _process(delta: float) -> void:
	if _prop == null or not _target.is_inside_tree():
		return
	var alive: bool = not get_parent().is_dead() and not get_parent().is_knocked_out()
	_prop.set_lit(alive)
	if not alive:
		_exhale.emitting = false
		_grip.grip = 0.0
		_ik.stop()
		return
	if not _ik.is_running():
		_clock = 0.0
		_ik.start()
	_clock = fposmod(_clock + delta, 12.0)
	# Rest at lips, reach, lower for a pause, then return and release.
	# Stage the action like a real smoking gesture: shape the pinch while the
	# empty hand approaches, move the cigar only after contact, seat it at the
	# lips on return, then release the fingers and arm. Quintic easing keeps
	# velocity and acceleration continuous at every hand-off.
	var reach := _ease_range(2.7, 4.1, _clock) * (1.0 - _ease_range(8.85, 10.35, _clock))
	var grip := _ease_range(2.7, 3.05, _clock) * (1.0 - _ease_range(10.0, 10.35, _clock))
	# Arrive with a relaxed pinch already shaped. On return, open the fingers
	# while the wrist is still seated at the lips, before the elbow drops.
	var pinch_shape := 0.28 * _ease_range(3.15, 3.90, _clock) + 0.72 * _ease_range(4.04, 4.40, _clock)
	var finger_grip := pinch_shape * (1.0 - _ease_range(8.47, 8.85, _clock))
	# Brief contact holds at both ends prevent the cigar from looking magnetized
	# to the hand: 0.35 s to secure it, 0.40 s to reseat and release it.
	_lower_weight = _ease_range(4.45, 5.75, _clock) * (1.0 - _ease_range(7.1, 8.45, _clock))
	var lowered := _lower_weight > 0.25
	if lowered and not _was_lowered:
		_exhale.burst()
	_was_lowered = lowered
	var returning := _clock >= 7.1 and _clock < 8.45
	_prop.global_transform = _smoking_pose(_lower_weight, returning)
	# Keep the cigar across the fingers and the wrist below the pinch.
	# The right palm faces back toward the officer as he raises the cigar.
	var hand_pose := _prop.global_transform * Transform3D(
		Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN), Vector3(-0.032, 0.060, 0.100)
	)
	if reach < 1.0 and _wrist_bone >= 0:
		hand_pose = _free_hand_pose(hand_pose, reach)
	# Let the upper arm start the reach and settle after the wrist on release.
	var elbow_reach := _ease_range(2.62, 4.0, _clock) * (1.0 - _ease_range(8.96, 10.45, _clock))
	var elbow_drop := _ease_range(4.54, 5.84, _clock) * (1.0 - _ease_range(7.02, 8.36, _clock))
	var pole := ELBOW_AT_SIDE.lerp(ELBOW_AT_LIPS.lerp(ELBOW_LOWERED, elbow_drop), elbow_reach)
	var actor := get_parent() as Node3D
	_ik.magnet = _skeleton.to_local(actor.to_global(pole))
	_target.global_transform = hand_pose
	_ik.interpolation = grip
	_grip.grip = finger_grip


func _smoking_pose(weight: float, returning: bool = false) -> Transform3D:
	var mouth := _head.global_transform * Transform3D(
		Basis.from_euler(Vector3(deg_to_rad(100), 0, 0)), mouth_position
	)
	var actor := get_parent() as Node3D
	var lowered := actor.global_transform * Transform3D(
		Basis.from_euler(Vector3(deg_to_rad(88), 0, -0.3)), LOWERED_POSITION
	)
	var t := clampf(weight, 0.0, 1.0)
	var pose := mouth.interpolate_with(lowered, t)
	if returning:
		pose.origin = _cubic_point(
			lowered.origin,
			actor.to_global(RAISE_CONTROL_1),
			actor.to_global(RAISE_CONTROL_2),
			mouth.origin,
			1.0 - t
		)
	else:
		pose.origin = _cubic_point(
			mouth.origin,
			actor.to_global(LOWER_CONTROL_1),
			actor.to_global(LOWER_CONTROL_2),
			lowered.origin,
			t
		)
	return pose


func _ease_range(start: float, finish: float, value: float) -> float:
	var t := clampf(inverse_lerp(start, finish, value), 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


func _free_hand_pose(contact: Transform3D, reach: float) -> Transform3D:
	var actor := get_parent() as Node3D
	var walk := _skeleton.global_transform * _skeleton.get_bone_global_pose(_wrist_bone)
	# Steer the wrist directly. Blending shoulder and elbow rotations toward
	# the lips sends the empty hand forward before it starts moving upward.
	var pose := walk.interpolate_with(contact, reach)
	var side_offset := actor.global_basis * Vector3(-0.035, 0.0, 0.11)
	pose.origin += side_offset * (4.0 * reach * (1.0 - reach))
	return pose


func _cubic_point(start: Vector3, control_1: Vector3, control_2: Vector3, finish: Vector3, weight: float) -> Vector3:
	var inverse := 1.0 - weight
	return start * inverse * inverse * inverse \
		+ control_1 * 3.0 * inverse * inverse * weight \
		+ control_2 * 3.0 * inverse * weight * weight \
		+ finish * weight * weight * weight
