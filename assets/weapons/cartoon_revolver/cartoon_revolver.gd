class_name CartoonRevolver
extends Node3D
## Plays the supplied revolver clips and owns the six visual chamber states.

signal fired(muzzle: Transform3D)
signal dry_fired
signal ammo_changed(rounds: int, capacity: int)
signal reload_started
signal cases_released(spent: int)
signal cylinder_spun
signal cocked

const CAPACITY := 6
const FULL_CYLINDER := (1 << CAPACITY) - 1
const SHOT_TIME := 7.0 / 60.0
const EJECTOR_TIME := 40.0 / 60.0
const CASE_RELEASE_TIME := 51.0 / 60.0
const SEATED_TIME := 90.0 / 60.0
const ReloadHandoff := preload("res://scripts/presentation/reload_handoff.gd")
const CLIPS: Array[StringName] = [&"Idle", &"Shoot", &"DryFire", &"Cock", &"Reload"]
const CYLINDER_TURNS := {
	&"Shoot": Vector2(0.0, 6.0 / 60.0),
	&"DryFire": Vector2(0.0, 6.0 / 60.0),
	&"Cock": Vector2(0.0, 14.0 / 60.0),
	&"Reload": Vector2(118.0 / 60.0, 130.0 / 60.0),
}

@export var display_only: bool = false
@export var use_authored_kick: bool = false

@onready var anim: AnimationPlayer = find_child("AnimationPlayer", true, false)
@onready var rig: Skeleton3D = find_child("Skeleton3D", true, false)
@onready var right_grip: Marker3D = $RightHandGrip
@onready var left_grip: Marker3D = $LeftHandGrip

var live_mask: int = FULL_CYLINDER
var spent_mask: int = 0
var chamber: int = 0
var action: StringName = &"Idle"
var elapsed: float = 0.0
var ammo: int:
	get:
		var count := 0
		for index: int in CAPACITY:
			count += (live_mask >> index) & 1
		return count

var _swept_chamber: int = 0
var _turn_cylinder: bool = false
var _single_action_ready: bool = false
var _cylinder_axis: Vector3
var _cylinder_bone: int
var _cylinder_rest: Quaternion
var _muzzle_rest: Transform3D
var _right_wrist_offset: Transform3D
var _left_wrist_offset: Transform3D
var _held_scale: Basis
var _live_meshes: Array[MeshInstance3D] = []
var _case_meshes: Array[MeshInstance3D] = []
var _last_snapshot := Vector4i(-1, 0, 0, 0)
var _loader: MeshInstance3D
var _loader_rest: Vector3
var _fresh_rounds: MeshInstance3D
var _fresh_rounds_rest: Vector3
var _loader_shift := Vector3.ZERO


func _ready() -> void:
	_loader = find_child("SpeedLoader", true, false) as MeshInstance3D
	_loader_rest = _loader.position
	_fresh_rounds = find_child("FreshRounds", true, false) as MeshInstance3D
	_fresh_rounds_rest = _fresh_rounds.position
	var source := anim.get_animation_library(&"")
	var library := AnimationLibrary.new()
	_cylinder_bone = rig.find_bone(&"Cylinder")
	_cylinder_rest = rig.get_bone_rest(_cylinder_bone).basis.get_rotation_quaternion()
	for clip: StringName in source.get_animation_list():
		var animation := source.get_animation(clip).duplicate() as Animation
		for track: int in animation.get_track_count():
			var bone_name := animation.track_get_path(track).get_concatenated_subnames()
			if bone_name == "Cylinder" and animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				if clip == &"Shoot":
					var last: Quaternion = animation.track_get_key_value(track, animation.track_get_key_count(track) - 1)
					_cylinder_axis = (_cylinder_rest.inverse() * last).normalized().get_axis()
				animation.track_set_enabled(track, false)
			elif bone_name == "Recoil" and clip == &"Shoot" and not use_authored_kick:
				animation.track_set_enabled(track, false)
		library.add_animation(clip, animation)
	anim.remove_animation_library(&"")
	anim.add_animation_library(&"", library)
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for index: int in CAPACITY:
		_live_meshes.append(find_child("LiveRound%d" % index, true, false) as MeshInstance3D)
		_case_meshes.append(find_child("SpentCase%d" % index, true, false) as MeshInstance3D)
	_finish_spent_case_materials()
	# Preserve the authored flash textures and keep them out of the shadow pass.
	for flash: MeshInstance3D in find_children("MuzzleFlashFX*", "MeshInstance3D", true, false):
		flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface: int in flash.mesh.get_surface_count():
			var material := flash.mesh.surface_get_material(surface).duplicate() as BaseMaterial3D
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			flash.set_surface_override_material(surface, material)
	_play(&"Idle")
	_muzzle_rest = global_transform.affine_inverse() * _bone_pose(&"Muzzle")
	_held_scale = Basis.from_scale(scale)
	_right_wrist_offset = _hand_in_model(&"HandIK_R").affine_inverse() * right_grip.transform
	_left_wrist_offset = _hand_in_model(&"HandIK_L").affine_inverse() * left_grip.transform
	set_physics_process(not display_only and multiplayer.is_server())


func get_aim_transform() -> Transform3D:
	return global_transform * _muzzle_rest


func _finish_spent_case_materials() -> void:
	# Use separate materials so a fired chamber reads as a dark, empty case from either end.
	var finishes: Dictionary[StringName, BaseMaterial3D] = {}
	for casing: MeshInstance3D in _case_meshes:
		var mesh := casing.mesh.duplicate() as ArrayMesh
		for surface: int in mesh.get_surface_count():
			var source := mesh.surface_get_material(surface) as BaseMaterial3D
			var name_of_material := StringName(source.resource_name)
			if name_of_material not in [&"M_Brass", &"M_Primer"]:
				continue
			if not finishes.has(name_of_material):
				var finish := source.duplicate() as BaseMaterial3D
				finish.albedo_color = Color(0.39, 0.42, 0.46) if name_of_material == &"M_Brass" else Color(0.28, 0.28, 0.28)
				finish.roughness = 0.62
				finishes[name_of_material] = finish
			mesh.surface_set_material(surface, finishes[name_of_material])
		casing.mesh = mesh


func wrist_in_model(left: bool) -> Transform3D:
	if not left:
		return _hand_in_model(&"HandIK_R") * _right_wrist_offset
	var wrist := _hand_in_model(&"HandIK_L") * _left_wrist_offset
	if is_reloading():
		# The supplied IK is a point target. Give the skinned palm room beside
		# the cylinder and keep it behind the loader as the rounds seat.
		var opening := _reload_phase(0.02, 0.12, 0.45, 0.565)
		var passing_cylinder := _reload_phase(0.43, 0.48, 0.505, 0.55)
		var ejecting := _reload_phase(0.44, 0.60, 0.85, 0.98)
		var loading := _reload_phase(0.99, 1.09, 1.73, 1.87)
		var lifting_loader := _reload_phase(1.48, 1.54, 1.63, 1.72)
		var closing := _reload_phase(1.75, 1.91, 2.25, 2.46)
		wrist.origin.x -= 0.042 * opening + 0.017 * ejecting + 0.012 * loading + 0.035 * closing
		wrist.origin.y += 0.009 * passing_cylinder + 0.014 * loading + 0.010 * lifting_loader
		wrist.origin.z += 0.012 * loading
		wrist.origin += _loader_shift
	return wrist


func support_wrist_in_model() -> Transform3D:
	var support := left_grip.transform.interpolate_with(wrist_in_model(true), reload_hand_weight())
	if is_reloading():
		# Lead outward and down before the fingers turn up beside the cylinder.
		support.origin.x -= 0.030 * _reload_phase(0.05, 0.105, 0.147, 0.190)
		support.origin.y -= 0.022 * _reload_phase(0.04, 0.082, 0.128, 0.180)
	return support


func _reload_phase(start: float, reach: float, release: float, finish: float) -> float:
	return smoothstep(start, reach, elapsed) * (1.0 - smoothstep(release, finish, elapsed))


func fit_loader(pocket: Vector3, model_pose: Transform3D) -> void:
	_loader_shift = Vector3.ZERO
	_loader.position = _loader_rest
	_fresh_rounds.position = _fresh_rounds_rest
	if not is_reloading() or not pocket.is_finite():
		return
	var stages := ReloadHandoff.REVOLVER
	var reach := ReloadHandoff.reach(elapsed, stages)
	if reach <= 0.0:
		return
	_loader_shift = (model_pose.affine_inverse() * pocket - wrist_in_model(true).origin) * reach
	if elapsed >= stages.y:
		var displacement := global_basis * _loader_shift
		for part: MeshInstance3D in [_loader, _fresh_rounds]:
			var attachment := part.get_parent() as BoneAttachment3D
			if attachment != null:
				attachment.on_skeleton_update()
			part.position += part.get_parent_node_3d().global_basis.inverse() * displacement


func held_transform(wrist: Transform3D) -> Transform3D:
	var scaled := Transform3D(_held_scale, Vector3.ZERO)
	return (scaled * wrist).orthonormalized().affine_inverse() * scaled


func _hand_in_model(bone: StringName) -> Transform3D:
	# Fit the wrist in asset coordinates so pedestal and equipped scales can differ.
	return (global_transform.affine_inverse() * _bone_pose(bone)).orthonormalized()


func _bone_pose(bone_name: StringName) -> Transform3D:
	var index := rig.find_bone(bone_name)
	if index >= 0:
		return rig.global_transform * rig.get_bone_global_pose(index)
	return (find_child(String(bone_name), true, false) as Node3D).global_transform


func restore_load(mask: int, current_chamber: int, spent: int = 0) -> void:
	live_mask = mask & FULL_CYLINDER
	spent_mask = spent & FULL_CYLINDER & ~live_mask
	chamber = posmod(current_chamber, CAPACITY)
	_single_action_ready = false
	_play(&"Idle")
	ammo_changed.emit(ammo, CAPACITY)


func fire() -> void:
	if action != &"Idle" and not _single_action_ready:
		return
	var single := _single_action_ready
	_single_action_ready = false
	_swept_chamber = chamber if single else posmod(chamber + 1, CAPACITY)
	_turn_cylinder = not single
	var clip := &"Shoot" if live_mask & (1 << _swept_chamber) else &"DryFire"
	_play(clip, 6.0 / 60.0 if single else 0.0)
	if single:
		# Drop the cocked hammer directly into the authored shot pose.
		_physics_process(SHOT_TIME - elapsed + 0.0001)


func cock() -> bool:
	if action != &"Idle":
		return false
	_swept_chamber = posmod(chamber + 1, CAPACITY)
	_turn_cylinder = true
	_play(&"Cock")
	return true


func reload() -> void:
	if (action != &"Idle" and not _single_action_ready) or live_mask == FULL_CYLINDER:
		return
	_single_action_ready = false
	_swept_chamber = posmod(chamber + 1, CAPACITY)
	_turn_cylinder = true
	_play(&"Reload")
	reload_started.emit()


func is_reloading() -> bool:
	return action == &"Reload"


func is_busy() -> bool:
	return action != &"Idle" and not _single_action_ready


func reload_hand_weight() -> float:
	if not is_reloading():
		return 0.0
	return smoothstep(0.0, 0.18, elapsed) * (1.0 - smoothstep(2.39, 2.8, elapsed))


func cancel_action() -> void:
	_last_snapshot.x = -1
	_single_action_ready = false
	_play(&"Idle")


func _play(clip: StringName, start: float = 0.0) -> void:
	action = clip
	elapsed = start
	anim.play(clip)
	anim.seek(start, true)
	_apply_chambers()


func _physics_process(delta: float) -> void:
	if action == &"Idle" or _single_action_ready:
		return
	var previous := elapsed
	var length := anim.get_animation(action).length
	elapsed = minf(elapsed + delta, length)
	anim.seek(elapsed, true)
	if _turn_cylinder:
		var timing: Vector2 = CYLINDER_TURNS[action]
		if previous < timing.y and elapsed >= timing.y:
			chamber = _swept_chamber
	_apply_chambers()

	match action:
		&"Shoot", &"DryFire":
			if previous < SHOT_TIME and elapsed >= SHOT_TIME:
				if action == &"Shoot":
					var fired_chamber := 1 << chamber
					live_mask &= ~fired_chamber
					spent_mask |= fired_chamber
					_apply_chambers()
					ammo_changed.emit(ammo, CAPACITY)
					fired.emit(get_aim_transform())
				else:
					dry_fired.emit()
		&"Reload":
			if previous < CASE_RELEASE_TIME and elapsed >= CASE_RELEASE_TIME:
				if spent_mask != 0:
					# Capture the pose before the source clip shrinks the case bones.
					anim.seek(CASE_RELEASE_TIME, true)
					cases_released.emit(spent_mask)
					anim.seek(elapsed, true)
				live_mask = 0
				spent_mask = 0
				_apply_chambers()
				ammo_changed.emit(ammo, CAPACITY)
			if previous < SEATED_TIME and elapsed >= SEATED_TIME:
				live_mask = FULL_CYLINDER
				_apply_chambers()
				ammo_changed.emit(ammo, CAPACITY)
			var spin_start: float = CYLINDER_TURNS[&"Reload"].x
			if previous < spin_start and elapsed >= spin_start:
				cylinder_spun.emit()
	if elapsed >= length and action != &"Idle":
		if action == &"Cock":
			_single_action_ready = true
			cocked.emit()
		else:
			_play(&"Idle")


func _apply_chambers() -> void:
	var active_chamber := float(chamber)
	if action != &"Idle" and _turn_cylinder:
		var timing: Vector2 = CYLINDER_TURNS[action]
		if elapsed < timing.y:
			active_chamber += smoothstep(timing.x, timing.y, elapsed)
	rig.set_bone_pose_rotation(_cylinder_bone, _cylinder_rest * Quaternion(_cylinder_axis, TAU * active_chamber / CAPACITY))
	var ejecting := action == &"Reload" and elapsed >= EJECTOR_TIME and elapsed < SEATED_TIME
	for index: int in CAPACITY:
		var bit := 1 << index
		_live_meshes[index].visible = not ejecting and (bit & live_mask) != 0
		_case_meshes[index].visible = (bit & spent_mask) != 0


func cartridge(index: int, live: bool) -> MeshInstance3D:
	return _live_meshes[index] if live else _case_meshes[index]


func presentation_snapshot() -> Vector4i:
	var flags := live_mask | (spent_mask << CAPACITY) | (int(_turn_cylinder) << (2 * CAPACITY))
	return Vector4i(CLIPS.find(action), roundi(elapsed * 1000.0), chamber, flags)


func apply_presentation_snapshot(snapshot: Vector4i) -> void:
	if snapshot == _last_snapshot:
		return
	_last_snapshot = snapshot
	var clip := CLIPS[snapshot.x]
	var time := float(snapshot.y) / 1000.0
	if action != clip:
		anim.play(clip)
	action = clip
	elapsed = time
	chamber = snapshot.z
	live_mask = snapshot.w & FULL_CYLINDER
	spent_mask = (snapshot.w >> CAPACITY) & FULL_CYLINDER
	_turn_cylinder = (snapshot.w >> (2 * CAPACITY)) != 0
	anim.seek(elapsed, true)
	_apply_chambers()
