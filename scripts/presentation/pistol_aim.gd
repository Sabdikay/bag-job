class_name PistolAim
extends Node3D

const HIP_POSITION := Vector3(0.28, -0.28, -0.62)
const HIP_ROLL := deg_to_rad(7.0)
const RIFLE_HIP_POSITION := Vector3(0.23, -0.265, -0.36)
const RIFLE_HIP_ROLL := deg_to_rad(4.0)
const SHOTGUN_HIP_POSITION := Vector3(0.185, -0.223, -0.344)
const REVOLVER_HIP_POSITION := Vector3(0.238, -0.257, -0.55)
const REVOLVER_HIP_ROLL := deg_to_rad(4.0)
const PISTOL_SPRINT_GRIP := Vector3(0.205, -0.255, -0.38)
const RIFLE_SPRINT_GRIP := Vector3(0.22, -0.275, -0.265)
const PISTOL_SPRINT_ANGLES := Vector3(-24.0, 26.0, 13.0) * (PI / 180.0)
const RIFLE_SPRINT_ANGLES := Vector3(-19.0, 38.0, -11.0) * (PI / 180.0)
const ADS_SIGHT_POSITION := Vector3(0.0, 0.0, -0.39)
const RIFLE_ADS_SIGHT_POSITION := Vector3(0.0, 0.0, -0.32)
const REVOLVER_ADS_SIGHT_POSITION := Vector3(0.0, 0.0, -0.445)
const ADS_FOV_REDUCTION := 8.0
const ADS_SENSITIVITY := 0.75
const ADS_BLEND_SPEED := 16.0
const FREE_AIM_DEAD_ZONE := Vector2(1.25, 0.85) * (PI / 180.0)
const CAMERA_FOLLOW_RATE := 9.0
const WIDE_CAMERA_FOLLOW_RATE := 20.0
const CAMERA_YAW_RESPONSE := 24.0
const CAMERA_YAW_BRAKE_RATE := 13.0
const MAX_CAMERA_YAW_SPEED := deg_to_rad(600.0)
const FREE_AIM_YAW_RESPONSE := 44.0
const FREE_AIM_YAW_RETURN_RESPONSE := 16.0
const WIDE_BARREL_RESPONSE := 48.0
const HIP_SWAY_TIME := 0.03
const ADS_SWAY_TIME := 0.048
const HIP_SWAY_LIMIT := deg_to_rad(5.0)
const ADS_SWAY_LIMIT := deg_to_rad(6.0)
const SWAY_RESPONSE := 70.0
const SWAY_RECOVERY := 14.0
const ADS_GRIP_RESPONSE_BONUS := 6.0
const PISTOL_BARREL_RESPONSE := 36.0
const PISTOL_GRIP_RESPONSE := 8.0
const RIFLE_BARREL_RESPONSE := 27.0
const RIFLE_GRIP_RESPONSE := 5.5
const TUCKED_MUZZLE := Vector3(0.0, -0.18, 0.02)
const OBSTRUCTION_RADIUS := 0.085
const ADS_OBSTRUCTION_RADIUS := 0.038
const ADS_SIGHT_CLEARANCE := 0.135
const ADS_GRIP_CLEARANCE := 0.095
const ADS_BLOCK_BLEND_DISTANCE := 0.17
const EXTEND_RESPONSE := 12.0
const TUCKED_GRIP := Vector3(0.12, -0.13, -0.28)
const TUCKED_ANGLES := Vector3(12.0, 48.0, -5.0) * (PI / 180.0)
const RIFLE_INSPECTION_POSITION := Vector3(0.105, -0.154, -0.53)
const RIFLE_INSPECTION_DIRECTION := Vector3(-0.83, 0.48, -0.29)
const SIDEARM_INSPECTION_POSITION := Vector3(0.075, -0.100, -0.34)
const SIDEARM_INSPECTION_DIRECTION := Vector3(-0.91, 0.38, -0.25)
const INSPECTION_RESPONSE := 15.0

@export_range(0.0, 30.0) var free_aim_pitch_limit_degrees := 8.0

var inspecting_weapon := false

@onready var _camera: Camera3D = get_parent() as Camera3D
@onready var _base_fov: float = _camera.fov
@onready var _ads_fov: float = _base_fov - ADS_FOV_REDUCTION

var _aim_target := Vector2.ZERO
var _free_aim_yaw_target := 0.0
var _steering_free_aim_yaw := false
var _camera_yaw_speed := 0.0
var _camera_turn := Vector2.ZERO
var _sway_motion := Vector2.ZERO
var _turn_sway := Vector2.ZERO
var _barrel_aim := Vector2.ZERO
var _grip_aim := Vector2.ZERO
var _grip_pivot := Vector3.ZERO
var _support_grip_point := Vector3.ZERO
var _muzzle_point := Vector3.ZERO
var _sight_point := Vector3.ZERO
var _is_rifle: bool = false
var _is_revolver: bool = false
var _motion: WeaponMotionController
var _mounted_weapon: PistolWeapon
var _obstruction_query := PhysicsShapeQueryParameters3D.new()
var _obstruction_probe := SphereShape3D.new()
var _ready_pose := Transform3D.IDENTITY
var _extended_pose := Transform3D.IDENTITY
var _required_pullback := 0.0
var _pullback := 0.0
var _barrel_response := PISTOL_BARREL_RESPONSE
var _grip_response := PISTOL_GRIP_RESPONSE
var _ads_weight: float = 0.0
var _ads_entry_time_scale := 1.0
var _magnified_sight: MagnifiedSight
var _inspection_weight := 0.0
var _visible_ads_weight: float = 0.0
var _ads_position := Vector3.ZERO
var _ads_target_position := Vector3.ZERO
var _hip_position := HIP_POSITION
var _hip_roll := HIP_ROLL
var _world_shadow_modes: Dictionary[int, int] = {}
var _world_layers: Dictionary[int, int] = {}
var _view_materials := WeaponViewMaterials.new()


func _ready() -> void:
	_obstruction_probe.radius = OBSTRUCTION_RADIUS
	_obstruction_query.shape = _obstruction_probe
	_obstruction_query.collision_mask = 1 | CarryableLoot.PHYSICS_LAYER
	var player := _camera.get_parent() as CollisionObject3D
	if player != null:
		_obstruction_query.exclude = [player.get_rid()]


func mount_weapon(weapon: PistolWeapon, raised: float = 1.0) -> void:
	# Assign the view layers before the weapon enters light pairing.
	hide()
	var previous_parent := weapon.get_parent()
	if previous_parent != null:
		previous_parent.remove_child(weapon)
	add_child(weapon)
	weapon.transform = Transform3D.IDENTITY
	_mounted_weapon = weapon
	_motion = weapon.motion
	for part: GeometryInstance3D in weapon.find_children("*", "GeometryInstance3D", true, false):
		var part_id := part.get_instance_id()
		_world_shadow_modes[part_id] = part.cast_shadow
		_world_layers[part_id] = part.layers
		part.layers = PlayerViewLayers.FIRST_PERSON
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part is MeshInstance3D:
			_view_materials.bind(part)
	var rifle := PistolWeapon.uses_long_gun_pose(weapon.kind)
	_is_rifle = rifle
	_is_revolver = weapon.kind == PistolWeapon.Kind.REVOLVER
	refresh_weapon_markers(weapon)
	_ads_position = _ads_target_position
	_grip_pivot = _motion.to_local(weapon.right_hand_grip.global_position)
	_motion.grip_pivot = _grip_pivot
	_barrel_response = RIFLE_BARREL_RESPONSE if rifle else PISTOL_BARREL_RESPONSE
	_grip_response = RIFLE_GRIP_RESPONSE if rifle else PISTOL_GRIP_RESPONSE
	_hip_position = RIFLE_HIP_POSITION if rifle else HIP_POSITION
	_hip_roll = RIFLE_HIP_ROLL if rifle else HIP_ROLL
	if PistolWeapon.is_shotgun(weapon.kind):
		_hip_position = SHOTGUN_HIP_POSITION
	if _is_revolver:
		_hip_position = REVOLVER_HIP_POSITION
		_hip_roll = REVOLVER_HIP_ROLL
	reset_aim()
	transform = _draw_pose(transform, raised)
	_extended_pose = transform * _motion.transform
	_ready_pose = _extended_pose
	visible = true


func refresh_weapon_markers(weapon: PistolWeapon) -> void:
	if _motion != weapon.motion:
		return
	_ads_entry_time_scale = weapon.get_ads_entry_time_scale()
	var sight_position := RIFLE_ADS_SIGHT_POSITION if _is_rifle else ADS_SIGHT_POSITION
	if _is_revolver:
		sight_position = REVOLVER_ADS_SIGHT_POSITION
	if PistolWeapon.is_smg(weapon.kind):
		sight_position.z = -0.37
	var next_sight := weapon.get_magnified_sight()
	if is_instance_valid(_magnified_sight) and _magnified_sight != next_sight:
		_magnified_sight.hide_view()
	_magnified_sight = next_sight
	_ads_fov = _base_fov - ADS_FOV_REDUCTION
	if is_instance_valid(_magnified_sight):
		sight_position.z = -_magnified_sight.eye_distance
		_ads_fov = _base_fov
	_motion.sight_pivot = _motion.to_local(weapon.get_ads_sight().global_position)
	_sight_point = _motion.sight_pivot
	var forward_iron_sight := weapon.kind in [PistolWeapon.Kind.SCAR_L, PistolWeapon.Kind.AK103] \
		and not is_instance_valid(_magnified_sight)
	if PistolWeapon.is_smg(weapon.kind) or PistolWeapon.is_shotgun(weapon.kind) or forward_iron_sight:
		# The stock still needs room below the sight when the optic sits farther forward.
		sight_position.z = minf(sight_position.z, _motion.sight_pivot.z - _motion.stock_rear_point.z - 0.10)
	_ads_target_position = sight_position - _motion.sight_pivot
	_support_grip_point = _motion.to_local(weapon.left_hand_grip.global_position)
	var muzzle := weapon.get_view_muzzle()
	_muzzle_point = _motion.to_local(muzzle.global_position) if muzzle != null else _motion.sight_pivot


func restore_weapon_shadows() -> void:
	# Forward+ must unpair the view geometry from its lights before its layers change.
	if is_instance_valid(_mounted_weapon):
		_mounted_weapon.hide()
	if is_instance_valid(_magnified_sight):
		_magnified_sight.hide_view()
	_magnified_sight = null
	_view_materials.restore()
	for part_id: int in _world_shadow_modes:
		var part := instance_from_id(part_id) as GeometryInstance3D
		if part != null:
			part.cast_shadow = _world_shadow_modes[part_id] as GeometryInstance3D.ShadowCastingSetting
			part.layers = _world_layers[part_id]
	_world_shadow_modes.clear()
	_world_layers.clear()


func apply_look(look_delta: Vector2, aiming: bool) -> Vector2:
	if aiming:
		var magnification := _magnified_sight.magnification if is_instance_valid(_magnified_sight) else 1.0
		var ads_turn := look_delta * (ADS_SENSITIVITY / magnification)
		_sway_motion -= ads_turn * ADS_SWAY_TIME
		return ads_turn
	var next_aim := _aim_target + look_delta
	var yaw_limit := _screen_yaw_limit()
	var bounded := clamp_aim_offset(next_aim, yaw_limit)
	var pitch_overflow := next_aim.y - bounded.y
	var weapon_turn := bounded - clamp_aim_offset(_aim_target, yaw_limit)
	_sway_motion += (weapon_turn - Vector2(0.0, pitch_overflow)) * HIP_SWAY_TIME
	_steering_free_aim_yaw = _steering_free_aim_yaw or not is_zero_approx(look_delta.x)
	# Keep horizontal input past the screen edge for the camera to pick up after the barrel turns.
	_aim_target = Vector2(next_aim.x, bounded.y)
	return Vector2(0.0, pitch_overflow)


func get_aim_offset() -> Vector2:
	return _barrel_aim


func get_ads_weight() -> float:
	return _ads_weight


func get_visible_ads_weight() -> float:
	return _visible_ads_weight


func record_camera_turn(applied_turn: Vector2) -> void:
	_camera_turn += applied_turn


func follow_free_aim(delta: float, pitch_range: Vector2) -> Vector2:
	var yaw_limit := _screen_yaw_limit()
	var visible_yaw := clampf(_aim_target.x, -yaw_limit, yaw_limit)
	var wide_turn := _wide_turn_weight(visible_yaw, yaw_limit)
	var near_center := (_aim_target / FREE_AIM_DEAD_ZONE).limit_length() * FREE_AIM_DEAD_ZONE
	var excess := _aim_target - near_center
	var camera_delta := excess * (1.0 - exp(-CAMERA_FOLLOW_RATE * delta))
	var target_yaw_speed := 0.0
	if not is_zero_approx(visible_yaw):
		var progress := _barrel_aim.x / visible_yaw
		# Start following as the barrel moves rather than waiting for the edge.
		var readiness := smoothstep(0.25, 0.85, progress)
		var rate := lerpf(CAMERA_FOLLOW_RATE, WIDE_CAMERA_FOLLOW_RATE, wide_turn)
		target_yaw_speed = clampf(excess.x * rate * readiness, -MAX_CAMERA_YAW_SPEED, MAX_CAMERA_YAW_SPEED)
	var speed_blend := 1.0 - exp(-CAMERA_YAW_RESPONSE * delta)
	var yaw_step := target_yaw_speed * delta + (_camera_yaw_speed - target_yaw_speed) * speed_blend / CAMERA_YAW_RESPONSE
	_camera_yaw_speed = lerpf(_camera_yaw_speed, target_yaw_speed, speed_blend)
	# Leave room to brake as the camera approaches the target, including on long frames.
	var brake_step := excess.x * (1.0 - exp(-CAMERA_YAW_BRAKE_RATE * delta))
	camera_delta.x = clampf(yaw_step, minf(brake_step, 0.0), maxf(brake_step, 0.0))
	var brake_speed := (excess.x - camera_delta.x) * CAMERA_YAW_BRAKE_RATE
	_camera_yaw_speed = clampf(_camera_yaw_speed, minf(brake_speed, 0.0), maxf(brake_speed, 0.0))
	camera_delta.y = clampf(camera_delta.y, pitch_range.x, pitch_range.y)
	# Transfer the excess angle to the camera while preserving the intended world aim.
	_aim_target -= camera_delta
	_sway_motion -= camera_delta * HIP_SWAY_TIME
	return camera_delta


func clamp_aim_offset(offset: Vector2, yaw_limit: float = PI * 0.5) -> Vector2:
	if not offset.is_finite():
		return Vector2.ZERO
	var pitch_limit := deg_to_rad(free_aim_pitch_limit_degrees)
	return offset.clamp(Vector2(-yaw_limit, -pitch_limit), Vector2(yaw_limit, pitch_limit))


func get_aim_direction(offset: Vector2) -> Vector3:
	return _camera.global_basis * -_aim_basis(offset).z


func update_pose(
	delta: float, aiming: bool, following_camera: bool = true, reload_weight: float = 0.0,
	raised: float = 1.0, sprint_weight: float = 0.0
) -> void:
	if delta <= 0.0:
		return
	var ads_delta := delta / _ads_entry_time_scale if aiming else delta
	var blend := 1.0 - exp(-ADS_BLEND_SPEED * ads_delta)
	_ads_weight = lerpf(_ads_weight, 1.0 - reload_weight if aiming else 0.0, blend)
	_ads_position = _ads_position.lerp(_ads_target_position, blend)
	# Use the total mouse travel this frame to estimate turn speed.
	var sway_limit := ADS_SWAY_LIMIT if aiming else HIP_SWAY_LIMIT
	var sway_target := (_sway_motion / delta).limit_length(sway_limit)
	_sway_motion = Vector2.ZERO
	if aiming or sprint_weight > 0.0:
		_aim_target = Vector2.ZERO
	if aiming or not following_camera:
		_camera_yaw_speed = 0.0
	var grip_response := _grip_response + (ADS_GRIP_RESPONSE_BONUS if aiming else 0.0)
	var sway_rate := SWAY_RECOVERY if sway_target.is_zero_approx() else SWAY_RESPONSE
	_turn_sway = _turn_sway.lerp(sway_target, 1.0 - exp(-sway_rate * delta))
	var yaw_limit := _screen_yaw_limit()
	# Fade the hip turn lag as the sights line up with the camera. The separate
	# recoil spring can still move the weapon during a shot.
	var target := clamp_aim_offset(_aim_target + _turn_sway, yaw_limit) * (1.0 - _ads_weight)
	var barrel_response := lerpf(_barrel_response, WIDE_BARREL_RESPONSE, _wide_turn_weight(target.x, yaw_limit))
	if not aiming:
		var returning := not _steering_free_aim_yaw and absf(target.x) < absf(_free_aim_yaw_target)
		var yaw_response := FREE_AIM_YAW_RETURN_RESPONSE if returning else FREE_AIM_YAW_RESPONSE
		# Sample the moving target halfway through the frame so a long frame does not snap the barrel forward.
		var half_decay := exp(-yaw_response * delta * 0.5)
		var next_yaw := lerpf(target.x, _free_aim_yaw_target, half_decay * half_decay)
		target.x = lerpf(target.x, _free_aim_yaw_target, half_decay)
		_free_aim_yaw_target = next_yaw
	_steering_free_aim_yaw = false
	var barrel_decay := exp(-barrel_response * delta)
	var grip_decay := exp(-grip_response * delta)
	# Integrate the grip following the moving barrel over the frame.
	var barrel_follow := grip_response * (grip_decay - barrel_decay) / (barrel_response - grip_response)
	_grip_aim = _grip_aim.lerp(target, 1.0 - grip_decay) + (_barrel_aim - target) * barrel_follow
	_barrel_aim = clamp_aim_offset(_barrel_aim.lerp(target, 1.0 - barrel_decay), yaw_limit)
	if aiming:
		_free_aim_yaw_target = _barrel_aim.x
	_apply_pose(yaw_limit)
	if is_instance_valid(_motion):
		_motion.update_motion(delta, _ads_weight, _camera_turn, _camera.global_basis, global_basis)
		if _is_rifle:
			# Bring the magazine well into view while the support hand works.
			_motion.position += basis.inverse() * Vector3(0, _mounted_weapon.get_reload_view_lift() * reload_weight, 0)
		elif _is_revolver:
			# Turn the open cylinder and speedloader toward the camera.
			_motion.position += basis.inverse() * Vector3(-0.105, 0.065, -0.065) * reload_weight
			_motion.rotate_object_local(Vector3.UP, deg_to_rad(39.0) * reload_weight)
		else:
			# Lift the magazine swap into view.
			_motion.position += basis.inverse() * Vector3(-0.05, 0.055, -0.015) * reload_weight
		_frame_weapon(yaw_limit)
		transform = _draw_pose(transform, raised)
		_ready_pose = transform * _motion.transform
		_extended_pose = _ready_pose
		if sprint_weight > 0.0:
			var carry := _sprint_pose(raised) * _motion.transform
			var grip := (_ready_pose * _grip_pivot).lerp(carry * _grip_pivot, sprint_weight)
			var turn := _ready_pose.basis.slerp(carry.basis, sprint_weight)
			_extended_pose = Transform3D(turn, grip - turn * _grip_pivot)
		# Follow contact immediately, then ease the hands back to full reach.
		_pullback = maxf(_required_pullback, lerpf(_pullback, _required_pullback, 1.0 - exp(-EXTEND_RESPONSE * delta)))
		_apply_pullback(raised)
		_update_inspection_pose(delta)
		_motion.transform *= _mounted_weapon.get_view_action_pose()
		if is_instance_valid(_magnified_sight):
			var scope_weight := smoothstep(0.75, 0.99, _visible_ads_weight)
			if scope_weight > 0.0 and not inspecting_weapon and _pullback < 0.15:
				_magnified_sight.show_view(_camera, _motion.get_aim_recoil_basis(), scope_weight)
			else:
				_magnified_sight.hide_view()
	_camera.fov = lerpf(_base_fov, _ads_fov, _visible_ads_weight)
	_camera_turn = Vector2.ZERO


func _update_inspection_pose(delta: float) -> void:
	var target_weight := 1.0 if inspecting_weapon else 0.0
	_inspection_weight = lerpf(_inspection_weight, target_weight, 1.0 - exp(-INSPECTION_RESPONSE * delta))
	if _inspection_weight < 0.001:
		_inspection_weight = 0.0
		return
	# Move only the first-person render pose, keeping the shot and obstruction poses intact.
	var inspection_origin := RIFLE_INSPECTION_POSITION if _is_rifle else SIDEARM_INSPECTION_POSITION
	var direction := RIFLE_INSPECTION_DIRECTION if _is_rifle else SIDEARM_INSPECTION_DIRECTION
	var pose := Transform3D(Basis.looking_at(direction), inspection_origin)
	var current_pose := transform * _motion.transform
	_motion.transform = transform.affine_inverse() * current_pose.interpolate_with(pose, _inspection_weight)


func get_pullback() -> float:
	return _pullback


func get_inspection_weight() -> float:
	return _inspection_weight


func raise_for_shot() -> void:
	_extended_pose = _ready_pose
	_apply_pullback(1.0)


func _apply_pullback(raised: float) -> void:
	_view_materials.set_pullback(_pullback)
	_visible_ads_weight = _ads_weight
	if _pullback <= 0.00001:
		_motion.transform = transform.affine_inverse() * _extended_pose
		return
	# Interpolate the grip, not the muzzle. Even a wall flush with the eye
	# can only bring the hands as far back as the camera-relative tucked pose.
	var tucked_basis := Basis.from_euler(TUCKED_ANGLES)
	var tucked_pose := Transform3D(tucked_basis, TUCKED_GRIP - tucked_basis * _grip_pivot)
	# Lower the tucked endpoint too so full wall contact cannot hold up the gun.
	tucked_pose = _draw_pose(tucked_pose, raised)
	var grip := (_extended_pose * _grip_pivot).lerp(tucked_pose * _grip_pivot, _pullback)
	var turn := _extended_pose.basis.slerp(tucked_pose.basis, _pullback)
	if _ads_weight > 0.00001:
		# Make room along the bore before rotating away from the sightline.
		var extended_grip := _extended_pose * _grip_pivot
		var support := _extended_pose * _support_grip_point
		var sight := _extended_pose * _sight_point
		var room := maxf(0.0, minf(-sight.z - ADS_SIGHT_CLEARANCE,
			minf(-extended_grip.z, -support.z) - ADS_GRIP_CLEARANCE))
		var needed := _pullback * maxf(0.0, TUCKED_MUZZLE.z - (_extended_pose * _muzzle_point).z)
		var retracted_grip := extended_grip + Vector3.BACK * minf(needed, room)
		var blocked := smoothstep(room, room + ADS_BLOCK_BLEND_DISTANCE, needed)
		_visible_ads_weight *= 1.0 - blocked
		grip = grip.lerp(retracted_grip, _visible_ads_weight)
		turn = turn.slerp(_extended_pose.basis, _visible_ads_weight)
	_motion.transform = transform.affine_inverse() * Transform3D(turn, grip - turn * _grip_pivot)


func sample_obstruction() -> void:
	# Sweep the unretracted pose so contact stays stable while standing still.
	var muzzle := _extended_pose * _muzzle_point
	var grip := _extended_pose * _grip_pivot
	# In ADS sweep along the sight height. A diagonal sweep from the low hip
	# endpoint can hit a counter or sink below a clear line of sight.
	var sweep_start := TUCKED_MUZZLE
	sweep_start.y = lerpf(sweep_start.y, muzzle.y, _ads_weight)
	var reach := muzzle - sweep_start
	if reach.z >= -0.001:
		_required_pullback = 0.0
		return
	var space := _camera.get_world_3d().direct_space_state
	_obstruction_probe.radius = lerpf(OBSTRUCTION_RADIUS, ADS_OBSTRUCTION_RADIUS, _ads_weight)
	_required_pullback = 0.0
	for point: Vector3 in [muzzle, muzzle.lerp(grip, 0.5), grip]:
		# Start each parallel sweep at eye depth, even for the shorter grip path.
		var travel := clampf((point.z - TUCKED_MUZZLE.z) / reach.z, 0.0, 1.0)
		_obstruction_query.transform = Transform3D(Basis.IDENTITY, _camera.to_global(point - reach * travel))
		_obstruction_query.motion = Vector3.ZERO
		if not space.intersect_shape(_obstruction_query, 1).is_empty():
			_required_pullback = 1.0
			return
		_obstruction_query.motion = _camera.global_basis * reach * travel
		var fractions := space.cast_motion(_obstruction_query)
		_required_pullback = maxf(_required_pullback, travel * (1.0 - fractions[0]))


func _draw_pose(pose: Transform3D, raised: float) -> Transform3D:
	if raised >= 1.0:
		return pose
	var tucked := 1.0 - smoothstep(0.0, 1.0, raised)
	var grip := pose * _grip_pivot
	var tip_down := Basis(Vector3.RIGHT, deg_to_rad(-28.0) * tucked)
	var lowered_basis := tip_down * pose.basis
	var offset := Vector3(0.14, -0.49, 0.10) if _is_rifle else Vector3(0.09, -0.46, 0.14)
	return Transform3D(lowered_basis, grip + offset * tucked - lowered_basis * _grip_pivot)


func _sprint_pose(raised: float) -> Transform3D:
	var grip := RIFLE_SPRINT_GRIP if _is_rifle else PISTOL_SPRINT_GRIP
	var angles := RIFLE_SPRINT_ANGLES if _is_rifle else PISTOL_SPRINT_ANGLES
	var carry_basis := Basis.from_euler(angles)
	return _draw_pose(Transform3D(carry_basis, grip - carry_basis * _grip_pivot), raised)


func _frame_weapon(yaw_limit: float) -> void:
	# Frame the visible gun and both grips in the camera without moving the ballistic root.
	var recoil := _motion.get_recoil_translation()
	var visual_yaw := WeaponMotionController.soft_limit(_barrel_aim.x, deg_to_rad(_motion.hip_visual_yaw_limit), 0.68)
	var yaw_delta := (visual_yaw - _barrel_aim.x) * (1.0 - _ads_weight)
	if not is_zero_approx(yaw_delta):
		var turn := Basis(basis.inverse() * Vector3.UP, yaw_delta)
		var grip_anchor := _motion.transform * _grip_pivot - recoil
		_motion.transform = Transform3D(turn, grip_anchor - turn * grip_anchor) * _motion.transform
		recoil = turn * recoil

	# Reserve the framing position before the shot impulse so the kick can travel back.
	var view_pose := transform * _motion.transform
	view_pose.origin -= basis * recoil
	var muzzle := view_pose * _muzzle_point
	var grip := view_pose * _grip_pivot
	var support := view_pose * _support_grip_point
	# On a wide sweep the near grip can dip out of frame from perspective alone.
	var widest_yaw := maxf(absf(_barrel_aim.x), absf(_grip_aim.x))
	var sweep := smoothstep(0.012, 0.08, widest_yaw / yaw_limit) * (1.0 - _ads_weight)
	var half_height_per_meter := 1.0 / _camera.get_camera_projection().y.y
	var forward := maxf(_frame_depth_correction(muzzle, half_height_per_meter),
		maxf(_frame_depth_correction(grip, half_height_per_meter), _frame_depth_correction(support, half_height_per_meter)))
	forward *= sweep
	if _motion.stock_clearance > 0.0:
		var stock := view_pose * _motion.stock_rear_point
		var near_stock := -stock.z - absf(view_pose.basis.x.z) * _motion.stock_half_width
		var depth := maxf(near_stock, _camera.near)
		var apparent_scale := _motion.stock_clearance / depth
		var held_scale := WeaponMotionController.soft_limit(apparent_scale, 1.0, 0.82)
		var stock_push := _motion.stock_clearance / held_scale - near_stock
		var stock_weight := smoothstep(0.22, 0.57, widest_yaw / yaw_limit) * (1.0 - _ads_weight)
		forward = maxf(forward, stock_push * stock_weight)
	var half_width_per_meter := tan(yaw_limit)
	var forward_offset := Vector3.FORWARD * forward
	var muzzle_correction := _frame_correction(muzzle + forward_offset, half_width_per_meter, 0.92)
	var grip_correction := _frame_correction(grip + forward_offset, half_width_per_meter, 0.78)
	var support_correction := _frame_correction(support + forward_offset, half_width_per_meter, 0.78)
	var left_correction := minf(minf(muzzle_correction, grip_correction), minf(support_correction, 0.0))
	var right_correction := maxf(maxf(muzzle_correction, grip_correction), maxf(support_correction, 0.0))
	var correction := left_correction + right_correction
	# Let the grips leave the frame when a magnified sight is centered on the camera.
	if is_instance_valid(_magnified_sight):
		correction *= 1.0 - _ads_weight
	_motion.position += basis.inverse() * Vector3(correction, 0.0, -forward)


func _frame_correction(point: Vector3, half_width_per_meter: float, limit: float) -> float:
	var half_width := maxf(-point.z, _camera.near) * half_width_per_meter
	var normalized_x := point.x / half_width
	return (WeaponMotionController.soft_limit(normalized_x, limit, 0.78) - normalized_x) * half_width


func _frame_depth_correction(point: Vector3, half_height_per_meter: float) -> float:
	var depth := maxf(-point.z, _camera.near)
	var normalized_y := absf(point.y) / (depth * half_height_per_meter)
	var framed_y := WeaponMotionController.soft_limit(normalized_y, 0.94, 0.9)
	return depth + point.z + depth * ((normalized_y - framed_y) / maxf(framed_y, 0.001))


func reset_aim() -> void:
	if is_instance_valid(_magnified_sight):
		_magnified_sight.hide_view()
	_aim_target = Vector2.ZERO
	_free_aim_yaw_target = 0.0
	_steering_free_aim_yaw = false
	_camera_yaw_speed = 0.0
	_camera_turn = Vector2.ZERO
	_sway_motion = Vector2.ZERO
	_turn_sway = Vector2.ZERO
	_barrel_aim = Vector2.ZERO
	_grip_aim = Vector2.ZERO
	_ads_weight = 0.0
	_inspection_weight = 0.0
	_visible_ads_weight = 0.0
	_pullback = 0.0
	_view_materials.set_pullback(0.0)
	_required_pullback = 0.0
	if is_instance_valid(_motion):
		_motion.reset()
	_camera.fov = _base_fov
	_apply_pose(_screen_yaw_limit())
	_extended_pose = transform
	_ready_pose = transform


func _apply_pose(yaw_limit: float) -> void:
	var roll := Basis(Vector3.BACK, lerpf(_hip_roll, 0.0, _ads_weight))
	var pose_position := _hip_position.lerp(_ads_position, _ads_weight)
	var grip_position := pose_position + roll * _grip_pivot
	# Turn the rigid weapon around the grip while the grip itself catches up.
	var aim_basis := _aim_basis(_barrel_aim)
	var barrel_basis := aim_basis * roll
	var origin := _aim_basis(_grip_aim) * grip_position - barrel_basis * _grip_pivot
	var sight_origin := _ads_position - barrel_basis * _sight_point + _sight_point
	origin = origin.lerp(sight_origin, _ads_weight * _ads_weight)
	var wide_turn := _wide_turn_weight(_barrel_aim.x, yaw_limit)
	# In a wide sweep, carry the muzzle around the camera while retaining the same two-hand grip.
	var rest_muzzle := pose_position + roll * _muzzle_point
	var centered_muzzle := Vector3(0.0, rest_muzzle.y, -Vector2(rest_muzzle.x, rest_muzzle.z).length())
	var muzzle_offset := barrel_basis * _muzzle_point
	origin = origin.lerp(aim_basis * centered_muzzle - muzzle_offset, wide_turn)
	var muzzle := origin + muzzle_offset
	var edge := maxf(-muzzle.z, _camera.near) * tan(yaw_limit)
	origin.x += clampf(muzzle.x, -edge, edge) - muzzle.x
	transform = Transform3D(barrel_basis, origin)


func _screen_yaw_limit() -> float:
	return atan(1.0 / _camera.get_camera_projection().x.x)


func _wide_turn_weight(yaw: float, yaw_limit: float) -> float:
	return smoothstep(0.22, 0.95, absf(yaw) / yaw_limit)


func _aim_basis(offset: Vector2) -> Basis:
	return Basis.from_euler(Vector3(offset.y, offset.x, 0.0))
