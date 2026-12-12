class_name PlayerAvatarVisual
extends Node3D
## Canonical character rig/mesh contract shared by CoolGuy, HeistRobber, Dex, Cole, and future avatars.

const REFERENCE_UPPER_ARM := 0.2251
const REFERENCE_LOWER_ARM := 0.2151
const REFERENCE_STANDING_CAMERA_Y := 1.42
const STANDING_COLLAR_CLEARANCE := 0.14
const COLLAR_CLIP_LOOK_PITCH := deg_to_rad(38.0)
const MAX_STAND_LOOK_PITCH := deg_to_rad(85.0)
const DEFAULT_GRENADE_PIN_TIME := 8.0 / 30.0
const DEFAULT_GRENADE_RELEASE_TIME := 40.0 / 30.0

const _HEAD_BONES: Array[StringName] = [&"Head", &"LeftEye", &"RightEye"]
const _HEAD_NAME_FALLBACK: Array[StringName] = [&"CH_Head", &"CH_Eyes", &"CH_Hair", &"CH_Cap", &"CH_Face", &"CH_BalaclavaUp", &"CH_BalaclavaDown"]
const _HEAD_TOP_NAMES: Array[StringName] = [&"CH_Hair", &"CH_Cap"]
const _GARMENT_NAME_FALLBACK: Array[StringName] = [&"CH_TrackTop", &"CH_Sweater", &"CH_Hoodie", &"CH_Jacket"]
const _OVERLAY_NAME_FALLBACK: Array[StringName] = [&"CH_Vest", &"CH_Henley"]
const _WRIST_NAME_FALLBACK: Array[StringName] = [&"CH_Watch"]
const _HAND_NAME_FALLBACK: Array[StringName] = [&"CH_Hands"]
const _UPPER_BONES: Array[StringName] = [
	&"Neck", &"UpperChest", &"Chest", &"Spine",
	&"LeftShoulder", &"RightShoulder",
	&"LeftUpperArm", &"LeftLowerArm",
	&"RightUpperArm", &"RightLowerArm",
]
const _HAND_BONES: Array[StringName] = [
	&"LeftHand", &"RightHand",
	&"LeftThumbMetacarpal", &"RightThumbMetacarpal",
	&"LeftIndexProximal", &"RightIndexProximal",
]

@export var garment_mesh: String
@export var torso_overlay_mesh: String
@export var wrist_accessory_mesh: String
@export var grenade_pin_time := DEFAULT_GRENADE_PIN_TIME
@export var grenade_release_time := DEFAULT_GRENADE_RELEASE_TIME

var skeleton: Skeleton3D
var animator: AnimationPlayer
var garment: MeshInstance3D
var torso_overlay: MeshInstance3D
var wrist_accessory: MeshInstance3D
var hands_mesh: MeshInstance3D

var external_only_meshes: Array[MeshInstance3D] = []
var upper_body_meshes: Array[MeshInstance3D] = []
var lower_body_meshes: Array[MeshInstance3D] = []
var head_top_meshes: Array[Node3D] = []

var arm_scale := 1.0
var rest_eye_y := REFERENCE_STANDING_CAMERA_Y
var collar_top_y := 1.15
var standing_clip_pitch_rad := MAX_STAND_LOOK_PITCH
var wrist_cuff_radius := 0.049
var garment_cuff_radius := 0.050

var _calibrated := false


func _ready() -> void:
	calibrate_rig()


func calibrate_rig(force: bool = false) -> void:
	if _calibrated and not force:
		return
	_calibrated = true
	skeleton = find_child("Skeleton3D", true, false) as Skeleton3D
	animator = find_child("AnimationPlayer", true, false) as AnimationPlayer
	garment = _resolve_named_mesh(garment_mesh, _GARMENT_NAME_FALLBACK)
	torso_overlay = _resolve_named_mesh(torso_overlay_mesh, _OVERLAY_NAME_FALLBACK) if not torso_overlay_mesh.is_empty() else null
	wrist_accessory = _resolve_named_mesh(wrist_accessory_mesh, _WRIST_NAME_FALLBACK) if not wrist_accessory_mesh.is_empty() else null
	hands_mesh = _resolve_named_mesh("", _HAND_NAME_FALLBACK)
	_classify_meshes()
	_measure_proportions()


func _resolve_named_mesh(explicit_name: String, fallbacks: Array[StringName]) -> MeshInstance3D:
	if not explicit_name.is_empty():
		var found := find_child(explicit_name, true, false) as MeshInstance3D
		if found != null:
			return found
	for candidate: StringName in fallbacks:
		var found := find_child(String(candidate), true, false) as MeshInstance3D
		if found != null:
			return found
	return null


func _classify_meshes() -> void:
	external_only_meshes.clear()
	upper_body_meshes.clear()
	lower_body_meshes.clear()
	head_top_meshes.clear()
	var head_bone_ids := _bone_id_set(_HEAD_BONES)
	var upper_bone_ids := _bone_id_set(_UPPER_BONES)
	var hand_bone_ids := _bone_id_set(_HAND_BONES)
	var hip_y := 0.70
	if skeleton != null:
		var hips := skeleton.find_bone(&"Hips")
		if hips >= 0:
			hip_y = skeleton.get_bone_global_rest(hips).origin.y
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var mesh_name := StringName(mi.name)
		if mesh_name in _HEAD_TOP_NAMES:
			head_top_meshes.append(mi)
		if mi == hands_mesh or mi == wrist_accessory:
			continue
		if mesh_name in _HEAD_NAME_FALLBACK:
			external_only_meshes.append(mi)
			continue
		if mi == garment or mi == torso_overlay:
			upper_body_meshes.append(mi)
			continue
		# Auto-classify custom clothing/accessory meshes by skeleton skin weights.
		if skeleton != null:
			var category := _classify_mesh_by_weights(mi, hip_y, head_bone_ids, upper_bone_ids, hand_bone_ids)
			match category:
				&"external":
					external_only_meshes.append(mi)
					continue
				&"hands":
					if hands_mesh == null:
						hands_mesh = mi
					continue
				&"upper":
					upper_body_meshes.append(mi)
					continue
		lower_body_meshes.append(mi)


func _bone_id_set(names: Array[StringName]) -> Dictionary[int, bool]:
	var result: Dictionary[int, bool] = {}
	if skeleton == null:
		return result
	for bone_name: StringName in names:
		var idx := skeleton.find_bone(bone_name)
		if idx >= 0:
			result[idx] = true
	return result


func _classify_mesh_by_weights(mi: MeshInstance3D, hip_y: float,
		head_ids: Dictionary[int, bool], upper_ids: Dictionary[int, bool],
		hand_ids: Dictionary[int, bool]) -> StringName:
	var head_w := 0.0
	var upper_w := 0.0
	var hand_w := 0.0
	var total_w := 0.0
	var min_y := 999.0
	var max_y := -999.0
	for surface: int in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for v: Vector3 in verts:
			min_y = minf(min_y, v.y)
			max_y = maxf(max_y, v.y)
		if bones.is_empty() or weights.is_empty() or verts.is_empty():
			continue
		var stride := bones.size() / verts.size()
		for i: int in verts.size():
			for k: int in stride:
				var w := weights[i * stride + k]
				if w <= 0.01:
					continue
				var b := bones[i * stride + k]
				total_w += w
				if head_ids.has(b):
					head_w += w
				elif hand_ids.has(b):
					hand_w += w
				elif upper_ids.has(b):
					upper_w += w
	if total_w <= 0.001:
		return &"lower"
	if head_w / total_w > 0.45:
		return &"external"
	if hand_w / total_w > 0.55 and min_y > hip_y:
		return &"hands"
	if upper_w / total_w > 0.35 and min_y >= hip_y - 0.12 and max_y > hip_y + 0.15:
		return &"upper"
	return &"lower"


func _measure_proportions() -> void:
	if skeleton == null:
		return
	var r_upper := skeleton.find_bone(&"RightUpperArm")
	var r_lower := skeleton.find_bone(&"RightLowerArm")
	var r_hand := skeleton.find_bone(&"RightHand")
	if r_upper >= 0 and r_lower >= 0 and r_hand >= 0:
		var upper_len := skeleton.get_bone_rest(r_lower).origin.length()
		var lower_len := skeleton.get_bone_rest(r_hand).origin.length()
		arm_scale = (upper_len + lower_len) / (REFERENCE_UPPER_ARM + REFERENCE_LOWER_ARM)
	var eyes := find_child("CH_Eyes", true, false) as MeshInstance3D
	if eyes != null and eyes.mesh != null:
		rest_eye_y = eyes.mesh.get_aabb().get_center().y
	collar_top_y = _measure_collar_top_y()
	if collar_top_y > REFERENCE_STANDING_CAMERA_Y - STANDING_COLLAR_CLEARANCE:
		# Tall/high-collared garments sit close to eye level; fold to 1P torso before collar clips lens.
		standing_clip_pitch_rad = COLLAR_CLIP_LOOK_PITCH
	else:
		standing_clip_pitch_rad = MAX_STAND_LOOK_PITCH
	wrist_cuff_radius = _measure_radial_near_wrist(hands_mesh, -0.05, 0.012, 0.049)
	garment_cuff_radius = _measure_radial_near_wrist(garment, -0.05, 0.012, 0.050)


func _measure_collar_top_y() -> float:
	var max_y := 0.0
	for mi: MeshInstance3D in upper_body_meshes:
		if mi != null and mi.mesh != null:
			max_y = maxf(max_y, mi.mesh.get_aabb().end.y)
	return max_y if max_y > 0.1 else 1.15


func _measure_radial_near_wrist(mi: MeshInstance3D, min_along: float, max_along: float, fallback: float) -> float:
	if mi == null or mi.mesh == null or skeleton == null:
		return fallback
	var hand_idx := skeleton.find_bone(&"RightHand")
	var lower_idx := skeleton.find_bone(&"RightLowerArm")
	if hand_idx < 0 or lower_idx < 0:
		return fallback
	var rw := skeleton.get_bone_global_rest(hand_idx).origin
	var axis := (rw - skeleton.get_bone_global_rest(lower_idx).origin).normalized()
	var max_r := 0.0
	for surface: int in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			if v.x >= -0.25:
				continue
			var rel := v - rw
			var along := rel.dot(axis)
			if along >= min_along and along <= max_along:
				max_r = maxf(max_r, (rel - axis * along).length())
	return max_r if max_r > 0.01 else fallback


func apply_view_layers(local_player: bool, hide_upper: bool, show_body_arms: bool,
		external_bit: int, first_person_bit: int, upper_bit: int) -> void:
	var head_layers := external_bit if local_player else 1
	var upper_layers := (external_bit if hide_upper else (external_bit | upper_bit)) if local_player else 1
	var hands_layers := (external_bit | first_person_bit) if (local_player and show_body_arms) else (external_bit if local_player else 1)
	for mi: MeshInstance3D in external_only_meshes:
		if is_instance_valid(mi):
			mi.layers = head_layers
	for mi: MeshInstance3D in upper_body_meshes:
		if is_instance_valid(mi):
			mi.layers = upper_layers
	if is_instance_valid(hands_mesh):
		hands_mesh.layers = hands_layers
	if is_instance_valid(wrist_accessory):
		wrist_accessory.layers = hands_layers


## Capabilities & animation hooks (uniform defaults for CoolGuy baseline; overridden by subclasses).

func uses_custom_clips() -> bool:
	return false


func uses_authored_locomotion() -> bool:
	return false


func uses_procedural_crouch() -> bool:
	return true


func uses_grip_retargeting() -> bool:
	return arm_scale > 1.06 or arm_scale < 0.94


func hides_top_in_crouch() -> bool:
	return collar_top_y > 1.20


func has_procedural_tracksuit_sleeves() -> bool:
	return false


func prepare_mask(rig: Skeleton3D, initial_on: bool = false) -> PlayerBalaclava:
	var mask := PlayerBalaclava.fit_to_avatar(self, rig, headwear_meshes())
	mask.set_mask(initial_on)
	return mask


func headwear_meshes() -> Array[Node3D]:
	return head_top_meshes


func uses_authored_seat_motion() -> bool:
	return false


func car_enter_duration() -> float:
	return 0.42


func car_exit_duration() -> float:
	return 0.37


func start_driving() -> void:
	pass


func update_driving_pose(_speed: float, _steering: float, _delta: float) -> StringName:
	return &"Drive"


func reset_animation_state() -> void:
	pass
