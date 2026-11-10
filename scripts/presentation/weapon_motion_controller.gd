class_name WeaponMotionController
extends Node3D
## Local view pose. The weapon root retains the ballistic transform.

@export_range(0.5, 8.0, 0.05) var weapon_mass: float = 1.0

@export_group("Movement Inertia")
@export_range(30.0, 1000.0, 1.0) var position_spring_stiffness: float = 320.0
@export_range(2.0, 100.0, 0.5) var position_spring_damping: float = 34.0
@export_range(30.0, 1000.0, 1.0) var rotation_spring_stiffness: float = 420.0
@export_range(2.0, 100.0, 0.5) var rotation_spring_damping: float = 40.0
@export_range(0.0, 2.0, 0.01) var movement_inertia: float = 1.3

@export_group("Mouse Sway")
@export_range(0.0, 2.0, 0.01) var sway_amount: float = 0.65
@export_range(5.0, 50.0, 0.5) var sway_response: float = 26.0
@export_range(0.005, 0.05, 0.001, "suffix:m") var sway_position_limit: float = 0.024
@export_range(0.25, 5.0, 0.05, "suffix:°") var sway_angle_limit: float = 2.2

@export_group("Grip Limits")
@export var inertia_position_limits := Vector3(0.058, 0.036, 0.052)
@export_range(0.005, 0.08, 0.001, "suffix:m") var backward_inertia_limit: float = 0.028
@export var inertia_angle_limits := Vector3(3.2, 3.5, 2.3)
@export_range(20.0, 80.0, 0.5, "suffix:°") var hip_visual_yaw_limit: float = 52.0
@export var stock_rear_point := Vector3.ZERO
@export_range(0.0, 0.1, 0.001, "suffix:m") var stock_half_width: float = 0.0
@export_range(0.0, 0.4, 0.005, "suffix:m") var stock_clearance: float = 0.0

@export_group("Stride")
@export_range(0.0, 0.04, 0.001, "suffix:m") var bob_amplitude: float = 0.012
@export_range(0.0, 2.0, 0.01, "suffix:steps/m") var bob_frequency: float = 0.62
@export_range(5.0, 50.0, 0.5) var bob_response: float = 20.0

@export_group("Recoil")
@export_range(0.0, 5.0, 0.05) var recoil_impulse: float = 0.95
@export_range(0.0, 480.0, 1.0) var recoil_pitch_impulse: float = 125.0
@export_range(5.0, 50.0, 0.5) var recoil_response: float = 22.0

const MAX_CAMERA_SPEED := deg_to_rad(520.0)
const MAX_MOVEMENT_ACCELERATION := 26.0

var sight_pivot := Vector3.ZERO
var grip_pivot := Vector3.ZERO
var _sway := PoseSpring.new()
var _movement := PoseSpring.new()
var _bob := PoseSpring.new()
var _recoil := PoseSpring.new()
var _has_position_sample := false
var _previous_position := Vector3.ZERO
var _world_velocity := Vector3.ZERO
var _world_acceleration := Vector3.ZERO
var _ground_speed := 0.0
var _step_phase := 0.0


func sample_movement(world_position: Vector3, grounded: bool, delta: float) -> void:
	if delta <= 0.0:
		return
	var displacement := world_position - _previous_position
	_previous_position = world_position
	if not _has_position_sample or displacement.length_squared() > 1.0:
		_has_position_sample = true
		_world_velocity = Vector3.ZERO
		_world_acceleration = Vector3.ZERO
		_ground_speed = 0.0
		return
	var previous_velocity := _world_velocity
	_world_velocity = _world_velocity.lerp(displacement / delta, 1.0 - exp(-22.0 * delta))
	_world_acceleration = (_world_velocity - previous_velocity) / delta
	_ground_speed = Vector2(_world_velocity.x, _world_velocity.z).length() if grounded and absf(_world_velocity.y) < 0.7 else 0.0
	if _ground_speed < 0.12:
		_ground_speed = 0.0


func add_recoil() -> void:
	_recoil.position.velocity.z += recoil_impulse / weapon_mass
	_recoil.rotation.velocity.x += deg_to_rad(recoil_pitch_impulse) / weapon_mass


func get_recoil_translation() -> Vector3:
	return Vector3.BACK * soft_limit(_recoil.position.value.z, 0.075, 0.8)


func update_motion(delta: float, ads: float, camera_turn: Vector2, view_basis: Basis, weapon_basis: Basis) -> void:
	if delta <= 0.0:
		return
	var view_to_weapon := weapon_basis.inverse() * view_basis
	var turn_speed := (camera_turn / delta).limit_length(MAX_CAMERA_SPEED)
	var sway_position := Vector3(turn_speed.x, -turn_speed.y, 0.0) * (0.004 * sway_amount)
	var sway_rotation := Vector3(-turn_speed.y * 0.003, -turn_speed.x * 0.0015, -turn_speed.x * 0.006) * sway_amount
	_sway.advance(_soft_limit_length(sway_position, sway_position_limit),
		_soft_limit_length(sway_rotation, deg_to_rad(sway_angle_limit)), sway_response, 0.95, delta)

	var acceleration := (view_basis.inverse() * _world_acceleration).limit_length(MAX_MOVEMENT_ACCELERATION)
	var mass_scale := sqrt(weapon_mass)
	var inertia := movement_inertia * mass_scale
	var movement_position := -acceleration * (0.0014 * inertia)
	var movement_rotation := Vector3(-acceleration.z, 0.0, acceleration.x) * (0.0010 * inertia)
	# Scale damping with sqrt(mass) to retain the damping ratio as mass changes.
	_movement.position.advance(_soft_limit_length(movement_position, 0.076),
		position_spring_stiffness, position_spring_damping * mass_scale, weapon_mass, delta)
	_movement.rotation.advance(_soft_limit_length(movement_rotation, deg_to_rad(3.4)),
		rotation_spring_stiffness, rotation_spring_damping * mass_scale, weapon_mass, delta)

	_step_phase = fposmod(_step_phase + _ground_speed * bob_frequency * TAU * delta, TAU * 2.0)
	var pace := minf(_ground_speed / 4.0, 1.65)
	var stride := sin(_step_phase * 0.5)
	var contact := pow(0.5 + 0.5 * cos(_step_phase), 4.0) - 0.2734375
	var bob_position := Vector3(0.65 * stride, -contact, 0.24 * sin(_step_phase + 0.6)) * (bob_amplitude * pace)
	var bob_rotation := Vector3(0.7 * sin(_step_phase), 0.0, 0.6 * stride) * (bob_amplitude * pace)
	_bob.advance(bob_position, bob_rotation, bob_response, 1.0, delta)
	_recoil.advance(Vector3.ZERO, Vector3.ZERO, recoil_response, 1.0, delta)

	# At full ADS the model may slide along the sight line or roll about it.
	var hip := 1.0 - ads
	# Limit translation in view space so horizontal sway cannot become a push toward the camera.
	var position_offset := _sway.position.value + _movement.position.value + _bob.position.value
	var position_limits := inertia_position_limits
	if position_offset.z > 0.0:
		position_limits.z = backward_inertia_limit
	position_offset = view_to_weapon * _soft_limit_axes(position_offset, position_limits)
	var rotation_offset := _sway.rotation.value + _movement.rotation.value + _bob.rotation.value
	rotation_offset = _soft_limit_axes(rotation_offset, inertia_angle_limits * (PI / 180.0))
	# The shot impulse has its own allowance after the handling limits.
	rotation_offset.x += soft_limit(_recoil.rotation.value.x, deg_to_rad(8.0), 0.8)
	var offset := position_offset * Vector3(hip, hip, lerpf(0.24, 1.0, hip)) + get_recoil_translation()
	var angles := rotation_offset * Vector3(hip, hip, lerpf(0.2, 1.0, hip))
	var turn := Basis.from_euler(angles)
	var pivot := grip_pivot.lerp(sight_pivot, ads)
	transform = Transform3D(turn, offset + pivot - turn * pivot)


func reset() -> void:
	for layer: PoseSpring in [_sway, _movement, _bob, _recoil]:
		layer.reset()
	_has_position_sample = false
	_world_velocity = Vector3.ZERO
	_world_acceleration = Vector3.ZERO
	_ground_speed = 0.0
	_step_phase = 0.0
	transform = Transform3D.IDENTITY


static func soft_limit(value: float, limit: float, knee_ratio: float = 0.65) -> float:
	# Keep the slope continuous at the knee and approach the limit without a hard stop.
	if limit <= 0.0:
		return 0.0
	var knee := limit * knee_ratio
	var magnitude := absf(value)
	var excess := maxf(magnitude - knee, 0.0)
	var headroom := limit - knee
	return signf(value) * (minf(magnitude, knee) + headroom * excess / (headroom + excess))


func _soft_limit_axes(value: Vector3, limits: Vector3) -> Vector3:
	return Vector3(soft_limit(value.x, limits.x, 0.75),
		soft_limit(value.y, limits.y, 0.75), soft_limit(value.z, limits.z, 0.75))


func _soft_limit_length(value: Vector3, limit: float) -> Vector3:
	var magnitude := value.length()
	return value * (soft_limit(magnitude, limit) / magnitude) if magnitude > 0.0 else value


class PoseSpring:
	var position := Spring.new()
	var rotation := Spring.new()

	func advance(position_target: Vector3, rotation_target: Vector3, response: float, damping_ratio: float, delta: float) -> void:
		var stiffness := response * response
		var damping := 2.0 * response * damping_ratio
		position.advance(position_target, stiffness, damping, 1.0, delta)
		rotation.advance(rotation_target, stiffness, damping, 1.0, delta)

	func reset() -> void:
		for spring: Spring in [position, rotation]:
			spring.value = Vector3.ZERO
			spring.velocity = Vector3.ZERO


class Spring:
	var value := Vector3.ZERO
	var velocity := Vector3.ZERO

	func advance(target: Vector3, stiffness: float, damping: float, mass: float, delta: float) -> void:
		# Exact solution for a fixed target over this step, including either side of critical damping.
		var error := value - target
		var decay_rate := damping / (2.0 * mass)
		var frequency_squared := stiffness / mass
		var discriminant := frequency_squared - decay_rate * decay_rate
		var drift := velocity + decay_rate * error
		var decay := exp(-decay_rate * delta)
		var cosine := decay
		var sine := delta * decay
		if discriminant > 0.0001:
			var frequency := sqrt(discriminant)
			cosine = cos(frequency * delta) * decay
			sine = sin(frequency * delta) * decay / frequency
		elif discriminant < -0.0001:
			var root := sqrt(-discriminant)
			var slow := exp((-decay_rate + root) * delta)
			var fast := exp((-decay_rate - root) * delta)
			cosine = (slow + fast) * 0.5
			sine = (slow - fast) / (2.0 * root)
		value = target + error * cosine + drift * sine
		velocity = velocity * cosine - (decay_rate * velocity + frequency_squared * error) * sine
