extends Node3D
## Simulates the skinned loops in world space while the bag stays a rigid body.

const CHAINS := [&"CarryFront", &"CarryRear", &"Shoulder"]
const SOLVER_STEPS := 8
const DRAG := 6.0
const CONTACT_RADIUS := 0.009
const TELEPORT_DISTANCE := 0.70
const SETTLE_TIME := 0.32
const REST_LINEAR_SPEED := 0.10
const REST_ANGULAR_SPEED := 0.20


class Strap:
	var bones := PackedInt32Array()
	var rests: Array[Transform3D] = []
	var parent_inverses: Array[Transform3D] = []
	var lengths := PackedFloat32Array()
	var bend_limits := PackedFloat32Array()
	var points := PackedVector3Array()
	var previous := PackedVector3Array()


@onready var _skeleton: Skeleton3D = find_children("*", "Skeleton3D", true, false).front()
@onready var _body: RigidBody3D = get_parent()
@onready var _collision: CollisionShape3D = _body.get_node("Collision")

var _straps: Array[Strap] = []
var _last_pose: Transform3D
var _still_time := 0.0
var _was_worn := false
var _gravity: Vector3 = (
	ProjectSettings.get_setting("physics/3d/default_gravity_vector")
	* float(ProjectSettings.get_setting("physics/3d/default_gravity"))
)
var _contact: PhysicsRayQueryParameters3D
var _collision_points: PackedVector3Array


func _ready() -> void:
	_collision_points = (_collision.shape as ConvexPolygonShape3D).points
	_contact = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1, [_body.get_rid()])
	for prefix: StringName in CHAINS:
		var strap := Strap.new()
		while true:
			var bone := _skeleton.find_bone("%s_%02d" % [prefix, strap.bones.size()])
			if bone < 0:
				break
			strap.bones.append(bone)
			strap.rests.append(_skeleton.get_bone_global_rest(bone))
			var parent := _skeleton.get_bone_parent(bone)
			strap.parent_inverses.append(
				Transform3D.IDENTITY if parent < 0
				else _skeleton.get_bone_global_rest(parent).affine_inverse()
			)
		assert(strap.bones.size() > 2, "The duffel GLB needs three rigged straps.")
		for i: int in range(1, strap.bones.size()):
			strap.lengths.append(strap.rests[i - 1].origin.distance_to(strap.rests[i].origin))
		for i: int in range(2, strap.bones.size()):
			strap.bend_limits.append(strap.rests[i - 2].origin.distance_to(strap.rests[i].origin) * 0.88)
		_straps.append(strap)
	_last_pose = _skeleton.global_transform
	_reset_points(_last_pose)


func _physics_process(delta: float) -> void:
	var pose := _skeleton.global_transform
	var worn := _body.freeze
	var teleported := pose.origin.distance_squared_to(_last_pose.origin) > TELEPORT_DISTANCE * TELEPORT_DISTANCE
	if worn != _was_worn or teleported:
		_reset_points(pose)
		_still_time = 0.0
	_was_worn = worn
	_last_pose = pose

	var space := get_world_3d().direct_space_state
	var at_rest := not worn and _has_settled(space)
	_still_time = _still_time + delta if at_rest else 0.0
	if _still_time >= SETTLE_TIME:
		return

	var inverse := pose.affine_inverse()
	for strap: Strap in _straps:
		var last := strap.points.size() - 1
		strap.points[0] = pose * strap.rests[0].origin
		strap.points[last] = pose * strap.rests[last].origin
		for i: int in range(1, last):
			var start := strap.points[i]
			var velocity := Vector3.ZERO if at_rest else (start - strap.previous[i]) * exp(-DRAG * delta)
			var rest := pose * strap.rests[i].origin
			strap.points[i] += velocity.limit_length(0.17) + (_gravity + (rest - start) * 18.0) * delta * delta
			strap.previous[i] = start

		for pass_index: int in SOLVER_STEPS:
			for i: int in last - 1:
				_solve_distance(strap, i, i + 2, strap.bend_limits[i], true)
			for i: int in last:
				var segment := i if pass_index % 2 == 0 else last - i - 1
				_solve_distance(strap, segment, segment + 1, strap.lengths[segment], false)
			for i: int in range(1, last):
				strap.points[i] = pose * _outside_shell(inverse * strap.points[i])

		for i: int in range(1, last):
			strap.points[i] = _collide_world(space, strap.previous[i], strap.points[i])
		_apply_skin(strap, inverse)


func _has_settled(space: PhysicsDirectSpaceState3D) -> bool:
	if _body.sleeping:
		return true
	if _body.linear_velocity.length_squared() > REST_LINEAR_SPEED * REST_LINEAR_SPEED:
		return false
	if _body.angular_velocity.length_squared() > REST_ANGULAR_SPEED * REST_ANGULAR_SPEED:
		return false
	_contact.from = _body.global_position
	_contact.to = _contact.from + Vector3.DOWN * _support_distance()
	var hit := space.intersect_ray(_contact)
	return not hit.is_empty() and (hit.normal as Vector3).y >= 0.65


func _support_distance() -> float:
	var up_in_shape := _collision.global_basis.inverse() * Vector3.UP
	var support := 0.0
	for point: Vector3 in _collision_points:
		support = maxf(support, -point.dot(up_in_shape))
	return support + 0.035


func _reset_points(pose: Transform3D) -> void:
	for strap: Strap in _straps:
		strap.points.clear()
		for rest: Transform3D in strap.rests:
			strap.points.append(pose * rest.origin)
		strap.previous = strap.points.duplicate()


func _solve_distance(strap: Strap, left: int, right: int, target: float, bend: bool) -> void:
	var offset := strap.points[right] - strap.points[left]
	var distance := offset.length()
	if distance < 0.00001 or (bend and distance >= target):
		return
	var correction := offset * ((distance - target) / distance)
	var left_pinned := left == 0
	var right_pinned := right == strap.points.size() - 1
	if not left_pinned:
		strap.points[left] += correction if right_pinned else correction * 0.5
	if not right_pinned:
		strap.points[right] -= correction if left_pinned else correction * 0.5


func _outside_shell(point: Vector3) -> Vector3:
	# Approximate the soft bag with its rounded cross-section and tapered ends.
	var end := clampf((absf(point.x) - 0.30) / 0.105, 0.0, 1.0)
	var vertical_radius := lerpf(0.170, 0.139, end) if point.y > 0.147 else 0.141
	var width := lerpf(0.182, 0.153, end)
	var section := Vector2((point.y - 0.147) / vertical_radius, point.z / width)
	var radial := pow(absf(section.x), 2.6) + pow(absf(section.y), 2.6)
	if radial < 1.0 and absf(point.x) < 0.406:
		var boundary := 1.0 / pow(maxf(radial, 0.00001), 1.0 / 2.6)
		var corrected := Vector3(point.x, 0.147 + (point.y - 0.147) * boundary, point.z * boundary)
		if radial < 0.00001:
			corrected.y = 0.147 + vertical_radius
		var end_offset := 0.406 - absf(point.x)
		if end_offset < point.distance_to(corrected):
			point.x = signf(point.x) * 0.406
			return point
		return corrected
	return point


func _collide_world(space: PhysicsDirectSpaceState3D, start: Vector3, end: Vector3) -> Vector3:
	var motion := end - start
	if motion.length_squared() < 0.00000001:
		return end
	_contact.from = start
	_contact.to = end + motion.normalized() * CONTACT_RADIUS
	var hit := space.intersect_ray(_contact)
	if hit.is_empty():
		return end
	return (hit.position as Vector3) + (hit.normal as Vector3) * CONTACT_RADIUS


func _apply_skin(strap: Strap, inverse: Transform3D) -> void:
	for i: int in range(1, strap.bones.size() - 1):
		var rest := strap.rests[i]
		var direction := (inverse.basis * (strap.points[i + 1] - strap.points[i - 1])).normalized()
		var bone_rotation := Quaternion(rest.basis.y.normalized(), direction)
		var bone_transform := Transform3D(Basis(bone_rotation) * rest.basis, inverse * strap.points[i])
		var local := strap.parent_inverses[i] * bone_transform
		_skeleton.set_bone_pose_position(strap.bones[i], local.origin)
		_skeleton.set_bone_pose_rotation(strap.bones[i], local.basis.get_rotation_quaternion())
