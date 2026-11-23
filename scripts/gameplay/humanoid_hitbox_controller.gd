class_name HumanoidHitboxController
extends Node3D
## Manages anatomically accurate, skeleton-following hitboxes and wound marks for humanoid characters.

@export var skeleton_path: NodePath
@export var active: bool = true

var _skeleton: Skeleton3D
var _hitboxes: Array[DamageHitbox] = []
var _bone_indices: Dictionary = {} # DamageHitbox -> int
var _wound_pool: Array[MeshInstance3D] = []
static var _wound_mesh: QuadMesh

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
	add_to_group("humanoid_hit_surfaces")
	_init_resources()
	bind_skeleton(_find_skeleton())


func bind_skeleton(skeleton: Skeleton3D) -> void:
	if is_instance_valid(_skeleton) and _skeleton.skeleton_updated.is_connected(sync_hitboxes):
		_skeleton.skeleton_updated.disconnect(sync_hitboxes)
	_skeleton = skeleton
	_refresh_hitboxes()
	var profile: Dictionary = HumanoidMeshProfile.build(_skeleton, _hitboxes) if _skeleton != null else {}
	for hitbox: DamageHitbox in _hitboxes:
		if profile.has(hitbox.bone_name):
			var shape := hitbox.get_node("Shape") as CollisionShape3D
			shape.transform = Transform3D.IDENTITY
			shape.shape = profile[hitbox.bone_name]
	if _skeleton != null:
		_skeleton.skeleton_updated.connect(sync_hitboxes)
	sync_hitboxes()


func _physics_process(_delta: float) -> void:
	if active:
		sync_hitboxes()


func _process(_delta: float) -> void:
	if active:
		sync_hitboxes()


func set_pose_updates_enabled(enabled: bool) -> void:
	if not is_instance_valid(_skeleton):
		return
	set_process(enabled)
	set_physics_process(enabled)
	var connected := _skeleton.skeleton_updated.is_connected(sync_hitboxes)
	if enabled and not connected:
		_skeleton.skeleton_updated.connect(sync_hitboxes)
	elif not enabled and connected:
		_skeleton.skeleton_updated.disconnect(sync_hitboxes)
	sync_hitboxes()


func _init_resources() -> void:
	if _wound_mesh != null:
		return
	_wound_mesh = QuadMesh.new()
	_wound_mesh.size = Vector2(0.051, 0.051)
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/presentation/bullet_impact.gdshader")
	_wound_mesh.material = material


func _find_skeleton() -> Skeleton3D:
	if not skeleton_path.is_empty():
		var assigned := get_node_or_null(skeleton_path) as Skeleton3D
		if assigned != null:
			return assigned

	var current: Node = get_parent()
	while current != null:
		var found := current.find_child("Skeleton3D", true, false) as Skeleton3D
		if found != null:
			return found
		current = current.get_parent()
	return null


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
		var bone_pose: Transform3D = _current_bone_pose(b_idx)
		var pose := sk_global * bone_pose * hb.local_transform
		if hb.global_transform != pose:
			hb.global_transform = pose


func clear_injury_effects() -> void:
	for mark: MeshInstance3D in _wound_pool:
		if is_instance_valid(mark):
			mark.get_parent().remove_child(mark)
			mark.queue_free()
	_wound_pool.clear()


func spawn_injury_effect(impact_position: Vector3, normal: Vector3, hitbox: DamageHitbox) -> void:
	if hitbox == null:
		return

	sync_hitboxes()
	var mark: MeshInstance3D
	if _wound_pool.size() >= MAX_WOUNDS_PER_CHARACTER:
		mark = _wound_pool.pop_front()
		if mark.get_parent() != null:
			mark.get_parent().remove_child(mark)
	else:
		mark = MeshInstance3D.new()
		mark.mesh = _wound_mesh
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var skin := hitbox.body_part in ["head", "neck"]
	# Cloth can move slightly across the fitted triangle at joints.
	hitbox.attach_impact_mark(mark, impact_position, normal, 0.004 if skin else 0.009)
	mark.scale = Vector3.ONE * (0.82 if skin else 1.0)
	_wound_pool.append(mark)


func intersect_shot(from: Vector3, to: Vector3) -> Dictionary:
	if not active or _skeleton == null:
		return {}
	var nearest: Dictionary = {}
	var distance: float = INF
	for hitbox: DamageHitbox in _hitboxes:
		var shape: Shape3D = (hitbox.get_node("Shape") as CollisionShape3D).shape
		# Unweighted regions can retain their authored collision shape without
		# a triangle surface. A null get_meta default still logs a missing key.
		if shape == null or not shape.has_meta("hit_surface"):
			continue
		var surface := shape.get_meta("hit_surface") as TriangleMesh
		if surface == null:
			continue
		# Sample the current skeleton pose directly, not last physics frame's area.
		var pose: Transform3D = _skeleton.global_transform * _current_bone_pose(hitbox.bone_index)
		var inverse: Transform3D = pose.affine_inverse()
		var local_from := inverse * from
		var local_to := inverse * to
		if shape.has_meta("hit_bounds"):
			var bounds: AABB = shape.get_meta("hit_bounds")
			if not bounds.intersects_segment(local_from, local_to):
				continue
		var hit: Dictionary = {}
		if surface.has_method("intersect_segment"):
			hit = surface.call("intersect_segment", local_from, local_to)
		else:
			hit = _intersect_faces(shape.get_meta("hit_faces", PackedVector3Array()), local_from, local_to)
		if hit.is_empty():
			continue
		var point: Vector3 = pose * (hit.position as Vector3)
		var candidate: float = from.distance_squared_to(point)
		if candidate < distance:
			distance = candidate
			var normal: Vector3 = (pose.basis.inverse().transposed() * (hit.normal as Vector3)).normalized()
			if normal.dot(to - from) > 0.0:
				normal = -normal
			nearest = {"collider": hitbox, "position": point, "normal": normal}
	return nearest


func _intersect_faces(faces: PackedVector3Array, from: Vector3, to: Vector3) -> Dictionary:
	var nearest: Dictionary = {}
	var distance: float = INF
	for index in range(0, faces.size() - 2, 3):
		var point: Variant = Geometry3D.segment_intersects_triangle(from, to, faces[index], faces[index + 1], faces[index + 2])
		if point == null:
			continue
		var candidate := from.distance_squared_to(point)
		if candidate < distance:
			distance = candidate
			nearest = {"position": point, "normal": (faces[index + 1] - faces[index]).cross(faces[index + 2] - faces[index]).normalized()}
	return nearest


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


func _current_bone_pose(bone_index: int) -> Transform3D:
	var ragdoll := get_parent().get_node_or_null("Ragdoll") as HumanoidRagdoll
	if ragdoll != null and ragdoll.is_active():
		return ragdoll.get_bone_pose(bone_index)
	return _skeleton.get_bone_global_pose(bone_index)
