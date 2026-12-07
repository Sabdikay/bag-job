extends RefCounted
## Shared presentation timing for releasing a magazine and pulling fresh ammo from the belt.

const PISTOL := Vector3(0.32, 0.54, 0.78)
const RIFLE := Vector3(0.30, 0.58, 0.85)
const REVOLVER := Vector3(0.88, 1.08, 1.30)

var _discarded: Node3D
var _discard_pose: Transform3D
var _last_time := -1.0


## Use the same loose magazine as the AR-15 and keep the replacement attached to the wrist.
func fit_magazine(magazine: Node3D, model: Node3D, weapon_pose: Transform3D, nominal: Transform3D,
		wrist: Transform3D, hip_pocket: Vector3, time: float, stages: Vector3) -> Transform3D:
	var shift := Vector3.ZERO
	if hip_pocket.is_finite():
		shift = (weapon_pose.affine_inverse() * hip_pocket - wrist.origin) * reach(time, stages)
	present(magazine, model, nominal, shift, time, stages, true)
	wrist.origin += shift
	return wrist


func clear() -> void:
	if is_instance_valid(_discarded):
		_discarded.hide()
	_last_time = -1.0


static func pocket(skeleton: Skeleton3D) -> Vector3:
	var hips := skeleton.get_bone_global_pose(skeleton.find_bone(&"Hips"))
	return skeleton.to_global(hips.origin + Vector3(0.22, 0.10, 0.125))


static func reach(time: float, stages: Vector3) -> float:
	return smoothstep(stages.x, stages.y, time) * (1.0 - smoothstep(stages.y, stages.z, time))


static func free_hand_weight(time: float, stages: Vector3) -> float:
	var ramp := (stages.y - stages.x) * 0.25
	return smoothstep(stages.x, stages.x + ramp, time) * (1.0 - smoothstep(stages.y - ramp, stages.y, time))


static func relax_wrist(grip: Basis, straight: Vector3, forearm: Vector3, limit: float, weight: float) -> Basis:
	var bend := straight.angle_to(forearm)
	if bend <= limit:
		return grip
	var turn := Quaternion(straight, forearm)
	return Basis(Quaternion.IDENTITY.slerp(turn, (1.0 - limit / bend) * weight)) * grip


func present(
	magazine: Node3D, model: Node3D, nominal: Transform3D, shift: Vector3, time: float, stages: Vector3,
	refresh_copy: bool = false
) -> void:
	if time < 0.0 and _last_time < 0.0:
		return
	magazine.transform = nominal
	var dropped := time >= stages.x and time < stages.z + 0.2
	if dropped and _last_time >= 0.0 and _last_time < stages.x:
		if refresh_copy and is_instance_valid(_discarded):
			# Modules can swap the magazine mesh between successive reloads.
			_discarded.get_parent().remove_child(_discarded)
			_discarded.queue_free()
			_discarded = null
		if not is_instance_valid(_discarded):
			_discarded = magazine.duplicate(0) as Node3D
			_discarded.name = "DiscardedMagazine"
			model.add_child(_discarded)
			_discarded.top_level = true
		_discard_pose = magazine.global_transform.orthonormalized()
		# The pistol uses an animated scale to conceal its magazine between grabs.
		_discard_pose.basis = _discard_pose.basis.scaled_local(model.global_basis.get_scale())
		for round_node: Node3D in _discarded.find_children("Cartridge*", "Node3D", false, false):
			round_node.hide()
		_discarded.show()
	if is_instance_valid(_discarded):
		if not dropped or time < _last_time:
			_discarded.hide()
		if _discarded.visible:
			var fall := time - stages.x
			var tumble := _discard_pose.rotated_local(Vector3.RIGHT, 5.0 * fall)
			tumble.origin += model.global_basis.x.normalized() * (-0.15 * fall) + Vector3.DOWN * (0.32 * fall + 4.5 * fall * fall)
			_discarded.global_transform = tumble
	magazine.visible = time < stages.x or time >= stages.y
	if time >= stages.y and time < stages.z:
		magazine.position += magazine.get_parent_node_3d().global_basis.inverse() * (model.global_basis * shift)
	_last_time = time
