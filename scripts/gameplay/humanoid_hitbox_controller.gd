class_name HumanoidHitboxController
extends Node3D
## Manages anatomically accurate, skeleton-following hitboxes and wound marks for humanoid characters.

@export var skeleton_path: NodePath
@export var active: bool = true
@export var rebuild_skin_wounds: bool = true
@export var physics_areas_enabled: bool = true

var armor: CombatArmor
var _skeleton: Skeleton3D
var _hitboxes: Array[DamageHitbox] = []
var _bone_indices: Dictionary = {} # DamageHitbox -> int
var _rendered_bone_poses: Array[Transform3D] = []
var _posed_vertices: Dictionary[int, Dictionary] = {}
var _posed_bounds: Dictionary[Shape3D, Array] = {}
var _wound_pool: Array[MeshInstance3D] = []
var _wound_anchors: Dictionary[MeshInstance3D, Dictionary] = {}
static var _wound_material: ShaderMaterial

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
	if is_instance_valid(_skeleton) and _skeleton.skeleton_updated.is_connected(_update_rendered_pose):
		_skeleton.skeleton_updated.disconnect(_update_rendered_pose)
	if _skeleton != skeleton:
		clear_injury_effects()
	_skeleton = skeleton
	_rendered_bone_poses.clear()
	_posed_vertices.clear()
	_posed_bounds.clear()
	_refresh_hitboxes()
	var profile: Dictionary = HumanoidMeshProfile.build(_skeleton, _hitboxes) if _skeleton != null else {}
	for hitbox: DamageHitbox in _hitboxes:
		if profile.has(hitbox.bone_name):
			var shape := hitbox.get_node("Shape") as CollisionShape3D
			shape.transform = Transform3D.IDENTITY
			shape.shape = profile[hitbox.bone_name]
	if _skeleton != null:
		_skeleton.skeleton_updated.connect(_update_rendered_pose)
	if not physics_areas_enabled:
		set_physics_areas_enabled(false)
	sync_hitboxes()


func set_physics_areas_enabled(enabled: bool) -> void:
	physics_areas_enabled = enabled
	for hb: DamageHitbox in _hitboxes:
		hb.monitoring = enabled
		hb.monitorable = enabled
		hb.collision_layer = 2 if enabled else 0
		hb.collision_mask = 0


var _synced_physics_frame: int = -1


func _physics_process(_delta: float) -> void:
	if active:
		sync_hitboxes()
		_synced_physics_frame = Engine.get_physics_frames()


func _process(_delta: float) -> void:
	if active and _synced_physics_frame != Engine.get_physics_frames():
		sync_hitboxes()


func set_pose_updates_enabled(enabled: bool) -> void:
	if not is_instance_valid(_skeleton):
		return
	set_process(enabled)
	set_physics_process(enabled)
	sync_hitboxes()


func _init_resources() -> void:
	if _wound_material == null:
		_wound_material = ShaderMaterial.new()
		_wound_material.shader = preload("res://scripts/presentation/bullet_impact.gdshader")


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


func _has_live_skeleton() -> bool:
	return is_inside_tree() and is_instance_valid(_skeleton) and _skeleton.is_inside_tree()


func sync_hitboxes() -> void:
	if not _has_live_skeleton() or _hitboxes.is_empty():
		return

	if not physics_areas_enabled:
		var any_wound := false
		for hb: DamageHitbox in _hitboxes:
			if hb.get_child_count() > 1:
				any_wound = true
				break
		if not any_wound:
			return

	_skeleton.force_update_transform()
	var sk_global: Transform3D = _skeleton.global_transform
	for hb: DamageHitbox in _hitboxes:
		if not physics_areas_enabled and hb.get_child_count() <= 1:
			continue
		var b_idx: int = _bone_indices.get(hb, -1)
		if b_idx < 0:
			continue
		var bone_pose: Transform3D = _current_bone_pose(b_idx)
		var pose := sk_global * bone_pose * hb.local_transform
		if hb.global_transform != pose:
			hb.global_transform = pose


func _update_rendered_pose() -> void:
	# A queued skeleton update can arrive while a character model is detached.
	if not _has_live_skeleton():
		return
	var ragdoll := get_parent().get_node_or_null("Ragdoll") as HumanoidRagdoll
	if _wound_pool.is_empty() and (ragdoll == null or not ragdoll.is_active()):
		_rendered_bone_poses.clear()
		_posed_vertices.clear()
		_posed_bounds.clear()
		return
	# Godot restores the animation pose after this signal. Read the very
	# same modified transforms that will be uploaded for skinning.
	var pose_changed := _rendered_bone_poses.size() != _skeleton.get_bone_count()
	_rendered_bone_poses.resize(_skeleton.get_bone_count())
	for bone in _rendered_bone_poses.size():
		var pose := _skeleton.get_bone_global_pose(bone)
		if _rendered_bone_poses[bone] != pose:
			pose_changed = true
			_rendered_bone_poses[bone] = pose
	if pose_changed:
		_posed_vertices.clear()
		_posed_bounds.clear()
	for mark: MeshInstance3D in _wound_pool:
		if is_instance_valid(mark):
			_update_wound(mark, _wound_anchors[mark], pose_changed)


func clear_injury_effects() -> void:
	for mark: MeshInstance3D in _wound_pool:
		if is_instance_valid(mark):
			mark.queue_free()
	_wound_pool.clear()
	_wound_anchors.clear()


func spawn_injury_effect(impact_position: Vector3, normal: Vector3, hitbox: DamageHitbox,
		surface_hit: Dictionary = {}, covered: bool = false) -> void:
	if not _has_live_skeleton() or not is_instance_valid(hitbox) or not hitbox.is_inside_tree():
		return
	if not rebuild_skin_wounds:
		return
	if not surface_hit.has("face_index"):
		surface_hit = intersect_shot(impact_position + normal * 0.12, impact_position - normal * 0.08, false)
	if not surface_hit.has("face_index") or surface_hit.collider != hitbox:
		return
	var shape := (hitbox.get_node("Shape") as CollisionShape3D).shape
	var face_index: int = surface_hit.face_index
	var triangle: PackedVector3Array = shape.get_meta("hit_faces")
	var skin_faces: PackedInt32Array = shape.get_meta("hit_skin_faces")
	var sources: Array[Dictionary] = shape.get_meta("hit_skin_sources")
	if face_index < 0 or face_index * 4 + 3 >= skin_faces.size():
		return
	var first := face_index * 3
	var center: Vector3 = surface_hit.local_position
	var a := triangle[first]
	var b := triangle[first + 1]
	var c := triangle[first + 2]
	var u := (b - a).normalized()
	var face_normal := (b - a).cross(c - a).normalized()
	if face_normal.is_zero_approx():
		return
	var v := face_normal.cross(u)
	var source_offset := face_index * 4
	var source := sources[skin_faces[source_offset]]
	var skin_mesh := _skeleton.get_node_or_null(source.path) as MeshInstance3D
	if skin_mesh == null:
		return
	var vertices := PackedInt32Array()
	var uvs := PackedVector2Array()
	var diameter := 0.042 if hitbox.body_part in ["head", "neck"] else 0.051
	var radius := diameter * 0.5
	for chunk: Dictionary in shape.get_meta("hit_skin_chunks"):
		if not (chunk.rest_bounds as AABB).grow(radius).has_point(center):
			continue
		for index: int in chunk.faces:
			if skin_faces[index] != skin_faces[source_offset]:
				continue
			var start := (index >> 2) * 3
			var p := triangle[start]
			var q := triangle[start + 1]
			var r := triangle[start + 2]
			var candidate_normal := (q - p).cross(r - p).normalized()
			if face_normal.dot(candidate_normal) < 0.65:
				continue
			var bounds := AABB(p, Vector3.ZERO).expand(q).expand(r)
			if not bounds.grow(radius).has_point(center):
				continue
			for corner in 3:
				var offset := triangle[start + corner] - center
				uvs.append(Vector2(0.5, 0.5) + Vector2(offset.dot(u), offset.dot(v)) / diameter)
				vertices.append(skin_faces[index + 1 + corner])
	if vertices.is_empty():
		return
	var anchor := {"source": source, "source_index": skin_faces[source_offset], "skin_mesh": skin_mesh, "vertices": vertices, "uvs": uvs}
	var mark := _wound_pool.pop_front() as MeshInstance3D if _wound_pool.size() >= MAX_WOUNDS_PER_CHARACTER else MeshInstance3D.new()
	if mark.get_parent() == null:
		hitbox.add_child(mark)
	elif mark.get_parent() != hitbox:
		mark.reparent(hitbox, false)
	mark.mesh = ImmediateMesh.new()
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.set_instance_shader_parameter("fabric_impact", covered)
	_wound_pool.append(mark)
	_wound_anchors[mark] = anchor
	_update_wound(mark, anchor)


func _update_wound(mark: MeshInstance3D, anchor: Dictionary, pose_changed: bool = true) -> void:
	if not mark.is_inside_tree():
		anchor.erase("positions")
		return
	var skin_mesh: MeshInstance3D = anchor.skin_mesh
	if not is_instance_valid(skin_mesh) or not skin_mesh.is_inside_tree() or not skin_mesh.is_visible_in_tree():
		mark.hide()
		anchor.erase("positions")
		return
	mark.show()
	mark.layers = skin_mesh.layers
	mark.global_transform = _skeleton.global_transform
	if not pose_changed and anchor.has("positions"):
		return
	var mesh := mark.mesh as ImmediateMesh
	var source: Dictionary = anchor.source
	var vertices: PackedInt32Array = anchor.vertices
	var uvs: PackedVector2Array = anchor.uvs
	var positions := PackedVector3Array()
	for vertex in vertices:
		positions.append(_cached_skinned_vertex(anchor.source_index, source, vertex))
	if positions == anchor.get("positions"):
		return
	anchor["positions"] = positions
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _wound_material)
	for index in range(0, positions.size(), 3):
		var a := positions[index]
		# Godot uses clockwise front faces. Bias toward the rendered exterior.
		var normal := (positions[index + 2] - a).cross(positions[index + 1] - a).normalized()
		for corner in 3:
			mesh.surface_set_uv(uvs[index + corner])
			mesh.surface_add_vertex(positions[index + corner] + normal * 0.0008)
	mesh.surface_end()


func _skinned_vertex(source: Dictionary, index: int) -> Vector3:
	var vertices: PackedVector3Array = source.vertices
	var bones: PackedInt32Array = source.bones
	var weights: PackedFloat32Array = source.weights
	var bind_bones: PackedInt32Array = source.bind_bones
	var bind_poses: Array[Transform3D] = source.bind_poses
	var stride: int = source.stride
	var result := Vector3.ZERO
	for offset: int in range(index * stride, (index + 1) * stride):
		var bind := bones[offset]
		var bone := bind_bones[bind]
		if bone >= 0 and weights[offset] > 0.0:
			var vertex := bind_poses[bind] * vertices[index]
			var pose := _rendered_bone_poses[bone] if not _rendered_bone_poses.is_empty() else _skeleton.get_bone_global_pose(bone)
			result += (pose * vertex) * weights[offset]
	return result


func intersect_shot(from: Vector3, to: Vector3, include_armor: bool = true) -> Dictionary:
	if not active or not _has_live_skeleton():
		return {}
	var ragdoll := get_parent().get_node_or_null("Ragdoll") as HumanoidRagdoll
	var use_posed_skin := ragdoll != null and ragdoll.is_active() and not _rendered_bone_poses.is_empty()
	var nearest: Dictionary = {}
	if include_armor and armor != null:
		var pose := _skeleton.global_transform * _current_bone_pose(armor.chest.bone_index) * armor.visual.transform
		nearest = _surface_hit(armor.chest, armor.surface, armor.faces, pose, from, to)
		if not nearest.is_empty():
			nearest["armor_covered"] = true
	var distance := from.distance_squared_to(nearest.position) if not nearest.is_empty() else INF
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
			if not bounds.grow(0.18 if use_posed_skin else 0.0).intersects_segment(local_from, local_to):
				continue
		var hit: Dictionary = {}
		if use_posed_skin:
			var skin_inverse := _skeleton.global_transform.affine_inverse()
			hit = _intersect_posed_region(shape, skin_inverse * from, skin_inverse * to)
			pose = _skeleton.global_transform
		elif surface.has_method("intersect_segment"):
			hit = surface.call("intersect_segment", local_from, local_to)
		else:
			hit = _intersect_faces(shape.get_meta("hit_faces", PackedVector3Array()), local_from, local_to, shape)
		if not use_posed_skin and not hit.is_empty() and not _face_is_visible(shape, int(hit.get("face_index", -1))):
			hit = _intersect_faces(shape.get_meta("hit_faces"), local_from, local_to, shape)
		if hit.is_empty():
			continue
		var point: Vector3 = pose * (hit.position as Vector3)
		var candidate: float = from.distance_squared_to(point)
		if candidate < distance:
			distance = candidate
			var normal: Vector3 = (pose.basis.inverse().transposed() * (hit.normal as Vector3)).normalized()
			if normal.dot(to - from) > 0.0:
				normal = -normal
			nearest = {"collider": hitbox, "position": point, "normal": normal,
				"face_index": hit.get("face_index", -1), "local_position": hit.get("rest_position", hit.position)}
	return nearest


func _intersect_posed_region(shape: Shape3D, from: Vector3, to: Vector3) -> Dictionary:
	var chunks: Array = shape.get_meta("hit_skin_chunks")
	if not _posed_bounds.has(shape):
		var chunk_bounds: Array[AABB] = []
		for chunk: Dictionary in chunks:
			var posed := AABB()
			var first_bone := true
			# A weighted vertex lies inside the union AABB of its transformed bind points.
			for bone: int in chunk.bounds:
				var box: AABB = _rendered_bone_poses[bone] * (chunk.bounds[bone] as AABB)
				posed = box if first_bone else posed.merge(box)
				first_bone = false
			chunk_bounds.append(posed.grow(0.0001))
		_posed_bounds[shape] = chunk_bounds
	var bounds: Array = _posed_bounds[shape]
	var faces: PackedInt32Array = shape.get_meta("hit_skin_faces")
	var rest: PackedVector3Array = shape.get_meta("hit_faces")
	var sources: Array[Dictionary] = shape.get_meta("hit_skin_sources")
	var nearest: Dictionary = {}
	var best := INF
	for chunk_index in chunks.size():
		if not (bounds[chunk_index] as AABB).intersects_segment(from, to):
			continue
		for face: int in chunks[chunk_index].faces:
			var source_index := faces[face]
			var source := sources[source_index]
			var a := _cached_skinned_vertex(source_index, source, faces[face + 1])
			var b := _cached_skinned_vertex(source_index, source, faces[face + 2])
			var c := _cached_skinned_vertex(source_index, source, faces[face + 3])
			var point: Variant = Geometry3D.segment_intersects_triangle(from, to, a, b, c)
			if point == null:
				continue
			var distance := from.distance_squared_to(point)
			var index := face >> 2
			if distance >= best or not _face_is_visible(shape, index):
				continue
			var normal := (b - a).cross(c - a).normalized()
			var coordinates := Basis(b - a, c - a, normal).inverse() * ((point as Vector3) - a)
			var first := index * 3
			var rest_position := rest[first] + (rest[first + 1] - rest[first]) * coordinates.x \
				+ (rest[first + 2] - rest[first]) * coordinates.y
			best = distance
			nearest = {"position": point, "normal": normal, "face_index": index, "rest_position": rest_position}
	return nearest


func _cached_skinned_vertex(source_index: int, source: Dictionary, vertex: int) -> Vector3:
	if _rendered_bone_poses.is_empty():
		return _skinned_vertex(source, vertex)
	if not _posed_vertices.has(source_index):
		_posed_vertices[source_index] = {}
	var vertices := _posed_vertices[source_index]
	if not vertices.has(vertex):
		vertices[vertex] = _skinned_vertex(source, vertex)
	return vertices[vertex]


func _face_is_visible(shape: Shape3D, face_index: int) -> bool:
	var faces: PackedInt32Array = shape.get_meta("hit_skin_faces")
	if face_index < 0 or face_index * 4 >= faces.size():
		return false
	var sources: Array[Dictionary] = shape.get_meta("hit_skin_sources")
	var mesh := _skeleton.get_node_or_null(sources[faces[face_index * 4]].path) as MeshInstance3D
	return mesh != null and mesh.is_visible_in_tree()


func _surface_hit(hitbox: DamageHitbox, surface: TriangleMesh, faces: PackedVector3Array,
		pose: Transform3D, from: Vector3, to: Vector3) -> Dictionary:
	var inverse := pose.affine_inverse()
	var hit: Dictionary
	if surface.has_method("intersect_segment"):
		hit = surface.call("intersect_segment", inverse * from, inverse * to)
	else:
		hit = _intersect_faces(faces, inverse * from, inverse * to)
	if hit.is_empty():
		return {}
	var normal := (pose.basis.inverse().transposed() * (hit.normal as Vector3)).normalized()
	if normal.dot(to - from) > 0.0:
		normal = -normal
	return {"collider": hitbox, "position": pose * (hit.position as Vector3), "normal": normal}


func _intersect_faces(faces: PackedVector3Array, from: Vector3, to: Vector3, shape: Shape3D = null) -> Dictionary:
	var nearest: Dictionary = {}
	var distance: float = INF
	for index in range(0, faces.size() - 2, 3):
		var point: Variant = Geometry3D.segment_intersects_triangle(from, to, faces[index], faces[index + 1], faces[index + 2])
		if point == null:
			continue
		var candidate := from.distance_squared_to(point)
		var face_index := floori(index / 3.0)
		if candidate < distance and (shape == null or _face_is_visible(shape, face_index)):
			distance = candidate
			nearest = {"position": point, "face_index": face_index,
				"normal": (faces[index + 1] - faces[index]).cross(faces[index + 2] - faces[index]).normalized()}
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


func disable_for_corpse() -> void:
	active = false
	set_process(false)
	set_physics_process(false)
	if is_inside_tree() and is_in_group("humanoid_hit_surfaces"):
		remove_from_group("humanoid_hit_surfaces")
	if is_instance_valid(_skeleton) and _skeleton.skeleton_updated.is_connected(_update_rendered_pose):
		_skeleton.skeleton_updated.disconnect(_update_rendered_pose)
	for hb: DamageHitbox in _hitboxes:
		hb.monitoring = false
		hb.monitorable = false
		hb.collision_layer = 0


func get_skeleton() -> Skeleton3D:
	return _skeleton


func _current_bone_pose(bone_index: int) -> Transform3D:
	var ragdoll := get_parent().get_node_or_null("Ragdoll") as HumanoidRagdoll
	if ragdoll != null and ragdoll.is_active():
		return ragdoll.get_bone_pose(bone_index)
	return _skeleton.get_bone_global_pose(bone_index)
