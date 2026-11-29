class_name CorpseBone
extends PhysicalBone3D
## Stable interaction target for the host-authoritative corpse drag path.

const MAX_FALL_SPEED := 5.0
const MAX_UPWARD_SPEED := 1.1
const MAX_ANGULAR_SPEED := 8.0
const MAX_TURN_RATE := 28.0

var ragdoll: Node3D
var _last_rotation := Quaternion.IDENTITY


func track_orientation() -> void:
	_last_rotation = global_basis.orthonormalized().get_rotation_quaternion()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var linear := state.linear_velocity
	if linear.length_squared() > MAX_FALL_SPEED * MAX_FALL_SPEED or linear.y > MAX_UPWARD_SPEED:
		linear.y = minf(linear.y, MAX_UPWARD_SPEED)
		state.linear_velocity = linear.limit_length(MAX_FALL_SPEED)
	var angular := state.angular_velocity
	if angular.length_squared() > MAX_ANGULAR_SPEED * MAX_ANGULAR_SPEED:
		state.angular_velocity = angular.limit_length(MAX_ANGULAR_SPEED)
	var pose := state.transform
	var bone_rotation := pose.basis.orthonormalized().get_rotation_quaternion()
	var turn := _last_rotation.angle_to(bone_rotation)
	var allowed := MAX_TURN_RATE * state.step
	if turn > allowed:
		# Correct the actual body before skinning. Limiting velocity alone
		# leaves a one-frame snap from the contact solver on small limbs.
		bone_rotation = _last_rotation.slerp(bone_rotation, allowed / turn)
		pose.basis = Basis(bone_rotation).scaled_local(pose.basis.get_scale())
		state.transform = pose
	_last_rotation = bone_rotation


func get_prompt() -> String:
	return "E — Drag body" if ragdoll != null and ragdoll.can_drag_body() else ""


func interact(actor: CharacterBody3D) -> bool:
	return ragdoll.try_drag(actor, self) if ragdoll != null else false
