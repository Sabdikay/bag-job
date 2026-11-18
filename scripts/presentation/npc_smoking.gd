extends Node
## Cosmetic smoking cycle; the arm reaches the cigar before taking it away.

const CIGAR := preload("res://scenes/objects/smoking_cigar.tscn")
@export var mouth_position := Vector3(0.015, 0.075, 0.118)
var _prop: SmokingProp
var _skeleton: Skeleton3D
var _head: BoneAttachment3D
var _target: Node3D
var _grip: SkeletonModifier3D
var _ik: SkeletonIK3D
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
	_ik.override_tip_basis = true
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
	var grip := smoothstep(3.0, 3.7, _clock) * (1.0 - smoothstep(9.2, 10.0, _clock))
	_lower_weight = smoothstep(4.0, 5.0, _clock) * (1.0 - smoothstep(8.0, 9.0, _clock))
	var lowered := _lower_weight > 0.25
	if lowered and not _was_lowered:
		_exhale.burst()
	_was_lowered = lowered
	var mouth := _head.global_transform * Transform3D(Basis.from_euler(Vector3(deg_to_rad(100), 0, 0)), mouth_position)
	var lowered_pose: Transform3D = get_parent().global_transform * Transform3D(Basis.from_euler(Vector3(deg_to_rad(65), 0, -0.3)), Vector3(-0.28, 1.05, 0.25))
	_prop.global_transform = mouth.interpolate_with(lowered_pose, _lower_weight)
	_target.global_transform = preload("res://scripts/presentation/smoking_grip.gd").wrist_pose(_prop.global_transform)
	_ik.interpolation = grip
	_grip.grip = grip
