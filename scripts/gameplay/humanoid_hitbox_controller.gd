class_name HumanoidHitboxController
extends Node3D
## Manages anatomically accurate, skeleton-following hitboxes and wound marks for humanoid characters.

@export var skeleton_path: NodePath
@export var active: bool = true

var _skeleton: Skeleton3D
var _hitboxes: Array[DamageHitbox] = []
var _bone_indices: Dictionary = {} # DamageHitbox -> int
var _wound_pool: Array[MeshInstance3D] = []
var _wound_material: StandardMaterial3D
var _wound_mesh: SphereMesh

const MAX_WOUNDS_PER_CHARACTER := 16

const STANDARD_BONE_MAPPINGS: Dictionary = {
	&"head": [&"Head", &"head", &"mixamorig:Head", &"DEF-head"],
	&"neck": [&"Neck", &"neck", &"mixamorig:Neck", &"DEF-neck"],
	&"upper_torso": [&"UpperChest", &"Chest", &"upper_chest", &"chest", &"mixamorig:Spine2", &"mixamorig:Spine1"],
	&"lower_torso": [&"Hips", &"Spine", &"hips", &"spine", &"pelvis", &"mixamorig:Hips"],
	&"left_upper_arm": [&"LeftUpperArm", &"left_upper_arm", &"mixamorig:LeftArm", &"DEF-upper_arm.L"],
	&"left_lower_arm": [&"LeftLowerArm", &"left_lower_arm", &"mixamorig:LeftForeArm", &"DEF-forearm.L"],
	&"left_hand": [&"LeftHand", &"left_hand", &"mixamorig:LeftHand", &"DEF-hand.L"],
	&"right_upper_arm": [&"RightUpperArm", &"right_upper_arm", &"mixamorig:RightArm", &"DEF-upper_arm.R"],
	&"right_lower_arm": [&"RightLowerArm", &"right_lower_arm", &"mixamorig:RightForeArm", &"DEF-forearm.R"],
	&"right_hand": [&"RightHand", &"right_hand", &"mixamorig:RightHand", &"DEF-hand.R"],
	&"left_upper_leg": [&"LeftUpperLeg", &"left_upper_leg", &"mixamorig:LeftUpLeg", &"DEF-thigh.L"],
	&"left_lower_leg": [&"LeftLowerLeg", &"left_lower_leg", &"mixamorig:LeftLeg", &"DEF-shin.L"],
	&"left_foot": [&"LeftFoot", &"left_foot", &"mixamorig:LeftFoot", &"DEF-foot.L"],
	&"right_upper_leg": [&"RightUpperLeg", &"right_upper_leg", &"mixamorig:RightUpLeg", &"DEF-thigh.R"],
	&"right_lower_leg": [&"RightLowerLeg", &"right_lower_leg", &"mixamorig:RightLeg", &"DEF-shin.R"],
	&"right_foot": [&"RightFoot", &"right_foot", &"mixamorig:RightFoot", &"DEF-foot.R"],
}


func _ready() -> void:
	_init_resources()
	_find_skeleton()
	_refresh_hitboxes()
	if _skeleton != null:
		_skeleton.skeleton_updated.connect(sync_hitboxes)
	sync_hitboxes()


func _physics_process(_delta: float) -> void:
	if active:
		sync_hitboxes()


func _process(_delta: float) -> void:
	if active:
		sync_hitboxes()


func _init_resources() -> void:
	_wound_mesh = SphereMesh.new()
	_wound_mesh.radius = 0.026
	_wound_mesh.height = 0.018
	_wound_material = StandardMaterial3D.new()
	_wound_material.albedo_color = Color(0.1, 0.02, 0.02)
	_wound_material.roughness = 0.85
	_wound_mesh.material = _wound_material


func _find_skeleton() -> void:
	if not skeleton_path.is_empty():
		_skeleton = get_node_or_null(skeleton_path) as Skeleton3D
		if _skeleton != null:
			return

	var current: Node = get_parent()
	while current != null:
		var found := current.find_child("Skeleton3D", true, false) as Skeleton3D
		if found != null:
			_skeleton = found
			return
		current = current.get_parent()


func _refresh_hitboxes() -> void:
	_hitboxes.clear()
	_bone_indices.clear()

	for child: Node in get_children():
		var hb := child as DamageHitbox
		if hb == null:
			continue
		_hitboxes.append(hb)
		if _skeleton != null:
			var b_idx: int = _resolve_bone_for_hitbox(hb)
			_bone_indices[hb] = b_idx
			if b_idx >= 0:
				hb.bone_index = b_idx


func _resolve_bone_for_hitbox(hitbox: DamageHitbox) -> int:
	if _skeleton == null:
		return -1

	# 1. Direct bone_name
	if not hitbox.bone_name.is_empty():
		var idx := _skeleton.find_bone(String(hitbox.bone_name))
		if idx >= 0:
			return idx

	# 2. Check by hitbox node name
	var by_name := _skeleton.find_bone(hitbox.name)
	if by_name >= 0:
		return by_name

	# 3. Check alias mapping table
	var lower_name: StringName = StringName(hitbox.name.to_snake_case())
	if STANDARD_BONE_MAPPINGS.has(lower_name):
		var aliases: Array = STANDARD_BONE_MAPPINGS[lower_name]
		for alias: StringName in aliases:
			var idx := _skeleton.find_bone(String(alias))
			if idx >= 0:
				return idx

	# 4. Check body_part alias
	var part_name: StringName = StringName(hitbox.body_part.to_snake_case())
	if STANDARD_BONE_MAPPINGS.has(part_name):
		var aliases: Array = STANDARD_BONE_MAPPINGS[part_name]
		for alias: StringName in aliases:
			var idx := _skeleton.find_bone(String(alias))
			if idx >= 0:
				return idx

	return -1


func sync_hitboxes() -> void:
	if not is_instance_valid(_skeleton) or not _skeleton.is_inside_tree() or _hitboxes.is_empty():
		return

	_skeleton.force_update_transform()
	var sk_global: Transform3D = _skeleton.global_transform
	for hb: DamageHitbox in _hitboxes:
		var b_idx: int = _bone_indices.get(hb, -1)
		if b_idx < 0:
			continue
		var bone_pose: Transform3D = _skeleton.get_bone_global_pose(b_idx)
		hb.global_transform = sk_global * bone_pose * hb.local_transform


func clear_injury_effects() -> void:
	for mark: MeshInstance3D in _wound_pool:
		if is_instance_valid(mark):
			mark.get_parent().remove_child(mark)
			mark.queue_free()
	_wound_pool.clear()


func spawn_injury_effect(impact_position: Vector3, normal: Vector3, hitbox: DamageHitbox) -> void:
	if hitbox == null:
		return

	var mark: MeshInstance3D
	if _wound_pool.size() >= MAX_WOUNDS_PER_CHARACTER:
		mark = _wound_pool.pop_front()
		if mark.get_parent() != null:
			mark.get_parent().remove_child(mark)
	else:
		mark = MeshInstance3D.new()
		mark.mesh = _wound_mesh

	hitbox.attach_impact_mark(mark, impact_position, normal)
	_wound_pool.append(mark)


func get_hitbox_by_part(body_part: String) -> DamageHitbox:
	for hb: DamageHitbox in _hitboxes:
		if hb.body_part == body_part:
			return hb
	return null


func set_hitboxes_active(is_active: bool) -> void:
	active = is_active
	for hb: DamageHitbox in _hitboxes:
		hb.set_deferred("collision_layer", 2 if is_active else 0)


func get_skeleton() -> Skeleton3D:
	return _skeleton
