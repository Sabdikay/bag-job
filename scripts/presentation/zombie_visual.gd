class_name ZombieVisual
extends Node
## Stylized undead skinning, glowing eyes, riot helmet (Brute), and procedural shamble pose.

const HELMET_SCENE: PackedScene = preload("res://assets/props/zombie_mode/zombie_riot_helmet.glb")

const PROPS_TO_HIDE: PackedStringArray = [
	"CH_PropCup", "CH_PropPhone", "CH_PropBottle", "CH_Glasses", "CH_Earpiece", "Prop_Radio", "CH_Watch", "CH_Nails",
]

const SHADOW_SILHOUETTE_MESHES := {
	"CH_Head": true,
	"CH_Sweater": true,
	"CH_Top": true,
	"CH_Jacket": true,
	"CH_Chinos": true,
	"CH_Leggings": true,
	"CH_Trousers": true,
}

const SKIN_NAMES: PackedStringArray = ["CH_Head", "CH_Hands", "CH_Face"]

var _pose_modifier: SkeletonModifier3D
var _skeleton: Skeleton3D
var _helmet_attachment: BoneAttachment3D


class ZombieBodyPose extends SkeletonModifier3D:
	var alive := true
	var archetype := 0
	var move_weight := 0.0
	var attack_weight := 0.0
	var hit_twitch := 0.0
	var phase := 0.0

	var _upper_chest := -1
	var _neck := -1
	var _head := -1
	var _left_upper := -1
	var _left_lower := -1
	var _left_hand := -1
	var _right_upper := -1
	var _right_lower := -1
	var _right_hand := -1

	func bind_bones(skeleton: Skeleton3D) -> void:
		_upper_chest = skeleton.find_bone(&"UpperChest")
		_neck = skeleton.find_bone(&"Neck")
		_head = skeleton.find_bone(&"Head")
		_left_upper = skeleton.find_bone(&"LeftUpperArm")
		_left_lower = skeleton.find_bone(&"LeftLowerArm")
		_left_hand = skeleton.find_bone(&"LeftHand")
		_right_upper = skeleton.find_bone(&"RightUpperArm")
		_right_lower = skeleton.find_bone(&"RightLowerArm")
		_right_hand = skeleton.find_bone(&"RightHand")

	func _process_modification_with_delta(_delta: float) -> void:
		if not alive:
			return
		var sk := get_skeleton()
		if sk == null:
			return
		var reach := clampf(lerpf(0.75, 1.0, move_weight) + attack_weight * 0.25, 0.0, 1.0)
		if _upper_chest >= 0:
			var hunch := 0.16 if archetype == 1 else (0.10 if archetype == 2 else 0.12)
			hunch += hit_twitch * -0.18 + sin(phase * 1.3) * 0.04 * move_weight
			var twist := sin(phase * 0.9) * 0.10 * (0.4 + move_weight)
			var torso_rot := sk.get_bone_pose_rotation(_upper_chest)
			torso_rot *= Quaternion(Vector3.RIGHT, hunch) * Quaternion(Vector3.UP, twist)
			sk.set_bone_pose_rotation(_upper_chest, torso_rot.normalized())
		if _head >= 0:
			var cant := (-0.24 if archetype == 0 else 0.14) + sin(phase * 1.7) * 0.07
			var nod := hit_twitch * -0.28 + sin(phase * 2.1) * 0.06
			var head_rot := sk.get_bone_pose_rotation(_head)
			head_rot *= Quaternion(Vector3.FORWARD, cant) * Quaternion(Vector3.RIGHT, nod)
			sk.set_bone_pose_rotation(_head, head_rot.normalized())
		if _neck >= 0 and hit_twitch > 0.01:
			var neck_rot := sk.get_bone_pose_rotation(_neck)
			sk.set_bone_pose_rotation(_neck, (neck_rot * Quaternion(Vector3.RIGHT, hit_twitch * -0.22)).normalized())

		_pose_arm(sk, _left_upper, _left_lower, _left_hand, 1.0, reach, phase)
		_pose_arm(sk, _right_upper, _right_lower, _right_hand, -1.0, reach, phase + 1.35)

	func _pose_arm(sk: Skeleton3D, upper_idx: int, lower_idx: int, hand_idx: int, side: float, reach: float, sway_t: float) -> void:
		if upper_idx < 0 or lower_idx < 0 or hand_idx < 0:
			return
		var upper := sk.get_bone_global_pose(upper_idx)
		var lower := sk.get_bone_global_pose(lower_idx)
		var hand := sk.get_bone_global_pose(hand_idx)
		var upper_vec := lower.origin - upper.origin
		var forearm_vec := hand.origin - lower.origin
		var arm_len := upper_vec.length()
		var fore_len := forearm_vec.length()
		if arm_len < 0.001 or fore_len < 0.001:
			return
		var swing := sin(sway_t * 2.1) * (0.12 + 0.16 * move_weight)
		var attack_lift := sin(attack_weight * PI) * 0.55
		var target_upper_dir := Vector3(
			side * (0.12 if archetype == 2 else 0.08),
			-0.06 + swing * 0.5 + attack_lift + hit_twitch * 0.25,
			0.95
		).normalized()
		var blended_upper := upper_vec.normalized().slerp(target_upper_dir, 0.85 * reach).normalized()
		var q_upper := Quaternion(upper_vec.normalized(), blended_upper)
		upper.basis = (Basis(q_upper) * upper.basis).orthonormalized()
		sk.set_bone_global_pose(upper_idx, upper)

		lower = sk.get_bone_global_pose(lower_idx)
		lower.origin = upper.origin + blended_upper * arm_len
		var cur_fore := (sk.get_bone_global_pose(hand_idx).origin - lower.origin)
		if cur_fore.length_squared() < 0.00001:
			return
		var target_fore_dir := Vector3(
			side * (-0.06 if archetype == 1 else 0.03),
			0.05 + swing * 0.7 - attack_lift * 0.9,
			0.96
		).normalized()
		var blended_fore := cur_fore.normalized().slerp(target_fore_dir, 0.88 * reach).normalized()
		var q_fore := Quaternion(cur_fore.normalized(), blended_fore)
		lower.basis = (Basis(q_fore) * lower.basis).orthonormalized()
		sk.set_bone_global_pose(lower_idx, lower)


static func hide_ambient_props(persona: Node3D) -> void:
	for prop_name: String in PROPS_TO_HIDE:
		var node := persona.find_child(prop_name, true, false)
		if node != null:
			if node is CanvasItem or node is Node3D:
				node.hide()


static var _compact_mesh_cache: Dictionary = {}
static var _archetype_material_cache: Dictionary = {}
static var _merged_archetype_cache: Dictionary = {}
static var _shadow_proxy_material: StandardMaterial3D
static var _prewarmed: bool = false

const NO_SHADOW_MESHES := {
	"CH_Eyes": true,
	"CH_Watch": true,
	"CH_Nails": true,
	"CH_Face": true,
	"CH_ShirtCollar": true,
	"CH_Earpiece": true,
	"CH_Hair": true,
	"CH_Hands": true,
	"CH_Shoes": true,
	"ZombieRiotHelmet": true,
	"RiotHelmet": true,
	"Vest": true,
}

const ARCHETYPE_SCENES: Array[PackedScene] = [
	preload("res://scenes/characters/regular_citizen.tscn"),
	preload("res://scenes/characters/jogger.tscn"),
	preload("res://scenes/characters/bouncer.tscn"),
]


static func clear_caches() -> void:
	_compact_mesh_cache.clear()
	_archetype_material_cache.clear()
	_merged_archetype_cache.clear()
	_shadow_proxy_material = null
	_prewarmed = false


static func prewarm() -> void:
	if _prewarmed:
		return
	_prewarmed = true
	for archetype_idx: int in ARCHETYPE_SCENES.size():
		var packed: PackedScene = ARCHETYPE_SCENES[archetype_idx]
		if packed == null:
			continue
		var persona := packed.instantiate() as Node3D
		if persona == null:
			continue
		prepare_persona_meshes(persona, archetype_idx)
		var sk := persona.find_child("Skeleton3D", true, false) as Skeleton3D
		var hitboxes := persona.get_node_or_null(^"DamageHitboxes") as HumanoidHitboxController
		if sk != null and hitboxes != null:
			hitboxes._skeleton = sk
			hitboxes._refresh_hitboxes()
			HumanoidMeshProfile.build(sk, hitboxes._hitboxes)
		persona.free()


static func prepare_persona_meshes(persona: Node3D, archetype: int) -> void:
	var sk := persona.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		return
	if sk.has_meta(&"zombie_prepared"):
		return
	sk.set_meta(&"zombie_prepared", true)
	hide_ambient_props(persona)
	_disable_unused_modifiers(persona)
	_setup_cached_visuals(persona, sk, archetype)


static func collect_warmup_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for archetype_idx: int in ARCHETYPE_SCENES.size():
		if not _merged_archetype_cache.has(archetype_idx):
			prewarm()
		if _merged_archetype_cache.has(archetype_idx):
			var bundle: Dictionary = _merged_archetype_cache[archetype_idx]
			entries.append({
				"mesh": bundle["body_mesh"],
				"skin": bundle["skin"],
				"bones": bundle["bone_names"],
				"rests": bundle["bone_rests"],
			})
	var helmet := HELMET_SCENE.instantiate() as Node3D
	if helmet != null:
		for node: Node in helmet.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi != null and mi.mesh != null:
				entries.append({"mesh": mi.mesh, "material": mi.get_active_material(0)})
		helmet.free()
	return entries


static func _disable_unused_modifiers(persona: Node3D) -> void:
	var eye_motion := persona.find_child("EyeMotion", true, false) as SkeletonModifier3D
	if eye_motion != null:
		eye_motion.active = false
		eye_motion.set_process(false)


static func _get_or_build_compact_mesh(src: Mesh, mesh_name: String, override_max_edge: float = -1.0, min_lod_tris: int = 60) -> Mesh:
	if not (src is ArrayMesh):
		return src
	if src.get_blend_shape_count() > 0:
		return src
	var max_edge := override_max_edge if override_max_edge > 0.0 else (0.015 if (mesh_name == "CH_Head" or mesh_name == "CH_Hands") else 0.02)
	var src_id := src.resource_path if not src.resource_path.is_empty() else str(src.get_rid().get_id())
	var cache_key := "%s:%.3f:%d" % [src_id, max_edge, min_lod_tris]
	if _compact_mesh_cache.has(cache_key):
		return _compact_mesh_cache[cache_key] as Mesh
	var am := src as ArrayMesh
	var out := ArrayMesh.new()
	var changed := false
	for s: int in am.get_surface_count():
		var sd := RenderingServer.mesh_get_surface(am.get_rid(), s)
		var vcount: int = sd.get("vertex_count", 0)
		var base_tris: int = int(sd.get("index_count", 0)) / 3
		var fmt: int = am.surface_get_format(s)
		var arrays := am.surface_get_arrays(s)
		var mat := am.surface_get_material(s)
		var chosen_indices := PackedInt32Array()
		var lods: Array = sd.get("lods", [])
		if base_tris > 120 and not lods.is_empty():
			var bpi := 4 if vcount > 65535 else 2
			var best_bytes := PackedByteArray()
			for l: Dictionary in lods:
				var edge: float = float(l.get("edge_length", 99.0))
				var lb: PackedByteArray = l.get("index_data", PackedByteArray())
				var ltris := lb.size() / (bpi * 3)
				if edge <= max_edge and ltris >= min_lod_tris:
					best_bytes = lb
			if not best_bytes.is_empty():
				var nidx := best_bytes.size() / bpi
				chosen_indices.resize(nidx)
				if bpi == 2:
					for i: int in nidx:
						chosen_indices[i] = best_bytes.decode_u16(i * 2)
				else:
					for i: int in nidx:
						chosen_indices[i] = best_bytes.decode_u32(i * 4)
		if chosen_indices.is_empty():
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			if mat != null:
				out.surface_set_material(s, mat)
			continue
		changed = true
		var old_to_new := PackedInt32Array()
		old_to_new.resize(vcount)
		old_to_new.fill(-1)
		var keep_verts := PackedInt32Array()
		var new_indices := PackedInt32Array()
		new_indices.resize(chosen_indices.size())
		for i: int in chosen_indices.size():
			var ov := chosen_indices[i]
			var nv := old_to_new[ov]
			if nv == -1:
				nv = keep_verts.size()
				old_to_new[ov] = nv
				keep_verts.append(ov)
			new_indices[i] = nv
		var new_vcount := keep_verts.size()
		var bones_per_v := 8 if (fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) != 0 else 4
		var new_arrays: Array = []
		new_arrays.resize(Mesh.ARRAY_MAX)
		for a_idx: int in Mesh.ARRAY_MAX:
			if a_idx == Mesh.ARRAY_INDEX:
				new_arrays[a_idx] = new_indices
				continue
			var src_arr: Variant = arrays[a_idx]
			if src_arr == null:
				continue
			if a_idx == Mesh.ARRAY_BONES or a_idx == Mesh.ARRAY_WEIGHTS:
				if src_arr is PackedInt32Array:
					var d := PackedInt32Array()
					d.resize(new_vcount * bones_per_v)
					for k: int in new_vcount:
						var o := keep_verts[k] * bones_per_v
						var t := k * bones_per_v
						for b: int in bones_per_v:
							d[t + b] = src_arr[o + b]
					new_arrays[a_idx] = d
				elif src_arr is PackedFloat32Array:
					var d := PackedFloat32Array()
					d.resize(new_vcount * bones_per_v)
					for k: int in new_vcount:
						var o := keep_verts[k] * bones_per_v
						var t := k * bones_per_v
						for b: int in bones_per_v:
							d[t + b] = src_arr[o + b]
					new_arrays[a_idx] = d
			elif a_idx == Mesh.ARRAY_TANGENT and src_arr is PackedFloat32Array:
				var d := PackedFloat32Array()
				d.resize(new_vcount * 4)
				for k: int in new_vcount:
					var o := keep_verts[k] * 4
					var t := k * 4
					d[t] = src_arr[o]
					d[t + 1] = src_arr[o + 1]
					d[t + 2] = src_arr[o + 2]
					d[t + 3] = src_arr[o + 3]
				new_arrays[a_idx] = d
			elif src_arr is PackedVector3Array:
				var d := PackedVector3Array()
				d.resize(new_vcount)
				for k: int in new_vcount:
					d[k] = src_arr[keep_verts[k]]
				new_arrays[a_idx] = d
			elif src_arr is PackedVector2Array:
				var d := PackedVector2Array()
				d.resize(new_vcount)
				for k: int in new_vcount:
					d[k] = src_arr[keep_verts[k]]
				new_arrays[a_idx] = d
			elif src_arr is PackedColorArray:
				var d := PackedColorArray()
				d.resize(new_vcount)
				for k: int in new_vcount:
					d[k] = src_arr[keep_verts[k]]
				new_arrays[a_idx] = d
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arrays, [], {}, fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		if mat != null:
			out.surface_set_material(s, mat)
	var result: Mesh = out if changed else src
	_compact_mesh_cache[cache_key] = result
	return result


static func _material_signature(mat: Material, has_uv: bool, eight_bones: bool) -> String:
	var sm := mat as StandardMaterial3D
	if sm == null:
		return "%d:%s:%s" % [mat.get_rid().get_id() if mat != null else 0, str(has_uv), str(eight_bones)]
	var tex_path := sm.albedo_texture.resource_path if sm.albedo_texture != null else ""
	var ntex_path := sm.normal_texture.resource_path if sm.normal_texture != null else ""
	return "%s|%s|%s|%.2f|%.2f|%s|%s|%s|%s" % [
		sm.albedo_color.to_html(), tex_path, ntex_path, sm.roughness, sm.metallic,
		str(sm.emission_enabled), sm.emission.to_html() if sm.emission_enabled else "",
		str(has_uv), str(eight_bones),
	]


static func _merge_bucket_surfaces(bucket: Array, include_tex: bool) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var use_tangents := include_tex
	var use_uvs := include_tex
	var bones_per_v := 4
	for item: Dictionary in bucket:
		var arrays: Array = item["arrays"]
		var fmt: int = int(item["fmt"])
		if (fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) != 0:
			bones_per_v = 8
		if include_tex and (arrays[Mesh.ARRAY_TANGENT] == null or (arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).is_empty()):
			use_tangents = false
		if include_tex and (arrays[Mesh.ARRAY_TEX_UV] == null or (arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).is_empty()):
			use_uvs = false
	for item: Dictionary in bucket:
		var arrays: Array = item["arrays"]
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var b: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var idx_arr: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var base_v := verts.size()
		verts.append_array(v)
		if n != null and n.size() == v.size():
			normals.append_array(n)
		else:
			for _k in v.size():
				normals.append(Vector3.UP)
		if use_tangents:
			tangents.append_array(arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array)
		if use_uvs:
			uvs.append_array(arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array)
		bones.append_array(b)
		weights.append_array(w)
		var old_sz := indices.size()
		indices.resize(old_sz + idx_arr.size())
		for i: int in idx_arr.size():
			indices[old_sz + i] = idx_arr[i] + base_v
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	if use_tangents:
		out[Mesh.ARRAY_TANGENT] = tangents
	if use_uvs:
		out[Mesh.ARRAY_TEX_UV] = uvs
	out[Mesh.ARRAY_BONES] = bones
	out[Mesh.ARRAY_WEIGHTS] = weights
	out[Mesh.ARRAY_INDEX] = indices
	return [out, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if bones_per_v == 8 else 0]


static func _undead_material(base_mat: StandardMaterial3D, is_skin: bool, archetype: int) -> StandardMaterial3D:
	if base_mat == null:
		return null
	var skin_tint := Color(0.56, 0.66, 0.52) if archetype == 0 else (Color(0.50, 0.56, 0.48) if archetype == 1 else Color(0.45, 0.54, 0.43))
	var cloth_tint := Color(0.52, 0.56, 0.52) if archetype == 0 else (Color(0.45, 0.46, 0.50) if archetype == 1 else Color(0.42, 0.44, 0.48))
	var eye_glow := Color(0.85, 1.0, 0.25) if archetype == 0 else Color(1.0, 0.24, 0.14)
	var key := "%d:%s:%d" % [base_mat.get_instance_id(), str(is_skin), archetype]
	if _archetype_material_cache.has(key):
		return _archetype_material_cache[key] as StandardMaterial3D
	var mat := base_mat.duplicate() as StandardMaterial3D
	var mat_name := base_mat.resource_name.to_lower()
	if "eyewhite" in mat_name:
		mat.albedo_color = Color(0.14, 0.04, 0.04)
		mat.roughness = 0.35
	elif "pupil" in mat_name:
		mat.albedo_color = eye_glow
		mat.emission_enabled = true
		mat.emission = eye_glow
		mat.emission_energy_multiplier = 2.6
		mat.roughness = 0.2
	elif is_skin or "skin" in mat_name:
		mat.albedo_color = mat.albedo_color * skin_tint
		mat.roughness = maxf(mat.roughness, 0.78)
	elif not ("glass" in mat_name or "clear" in mat_name):
		mat.albedo_color = mat.albedo_color * cloth_tint
		mat.roughness = maxf(mat.roughness, 0.85)
	_archetype_material_cache[key] = mat
	return mat


static func _setup_cached_visuals(_persona: Node3D, skeleton: Skeleton3D, archetype: int) -> void:
	if _shadow_proxy_material == null:
		_shadow_proxy_material = StandardMaterial3D.new()
		_shadow_proxy_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if not _merged_archetype_cache.has(archetype):
		var surface_buckets: Dictionary = {}
		var bucket_order: Array[String] = []
		var bucket_mats: Dictionary = {}
		var shadow_items: Array = []
		var shared_skin: Skin = null
		for node: Node in skeleton.get_children():
			var mesh_inst := node as MeshInstance3D
			if mesh_inst == null or mesh_inst.mesh == null or not mesh_inst.visible:
				continue
			if shared_skin == null and mesh_inst.skin != null:
				shared_skin = mesh_inst.skin
			var is_skin := SKIN_NAMES.has(mesh_inst.name)
			var compact := _get_or_build_compact_mesh(mesh_inst.mesh, mesh_inst.name) as ArrayMesh
			if compact == null:
				continue
			for idx: int in compact.get_surface_count():
				var fmt := compact.surface_get_format(idx)
				var arrays := compact.surface_get_arrays(idx)
				if arrays[Mesh.ARRAY_BONES] == null or (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).is_empty():
					continue
				var base_mat := mesh_inst.get_active_material(idx) as StandardMaterial3D
				var mat: Material = _undead_material(base_mat, is_skin, archetype) if base_mat != null else compact.surface_get_material(idx)
				var has_uv := (fmt & Mesh.ARRAY_FORMAT_TEX_UV) != 0
				var eight_b := (fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) != 0
				var sig := _material_signature(mat, has_uv, eight_b)
				if not surface_buckets.has(sig):
					surface_buckets[sig] = []
					bucket_order.append(sig)
					bucket_mats[sig] = mat
				(surface_buckets[sig] as Array).append({"arrays": arrays, "fmt": fmt})
			if SHADOW_SILHOUETTE_MESHES.has(mesh_inst.name):
				var shadow_compact := _get_or_build_compact_mesh(mesh_inst.mesh, mesh_inst.name, 0.08, 30) as ArrayMesh
				if shadow_compact != null:
					for s_idx: int in shadow_compact.get_surface_count():
						var sfmt := shadow_compact.surface_get_format(s_idx)
						var sarr := shadow_compact.surface_get_arrays(s_idx)
						if sarr[Mesh.ARRAY_BONES] != null and not (sarr[Mesh.ARRAY_BONES] as PackedInt32Array).is_empty() and (sfmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) == 0:
							shadow_items.append({"arrays": sarr, "fmt": sfmt})
		var body_mesh := ArrayMesh.new()
		for sig: String in bucket_order:
			var merged := _merge_bucket_surfaces(surface_buckets[sig] as Array, true)
			var surf_idx := body_mesh.get_surface_count()
			body_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, merged[0] as Array, [], {}, int(merged[1]))
			if bucket_mats[sig] != null:
				body_mesh.surface_set_material(surf_idx, bucket_mats[sig] as Material)
		var shadow_mesh: ArrayMesh = null
		if not shadow_items.is_empty():
			var smerged := _merge_bucket_surfaces(shadow_items, false)
			shadow_mesh = ArrayMesh.new()
			shadow_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, smerged[0] as Array, [], {}, int(smerged[1]))
			shadow_mesh.surface_set_material(0, _shadow_proxy_material)
		var bone_names: Array[StringName] = []
		var bone_rests: Array[Transform3D] = []
		for b: int in skeleton.get_bone_count():
			bone_names.append(skeleton.get_bone_name(b))
			bone_rests.append(skeleton.get_bone_rest(b))
		_merged_archetype_cache[archetype] = {
			"body_mesh": body_mesh,
			"shadow_mesh": shadow_mesh,
			"skin": shared_skin,
			"bone_names": bone_names,
			"bone_rests": bone_rests,
		}

	var bundle: Dictionary = _merged_archetype_cache[archetype]
	var to_remove: Array[MeshInstance3D] = []
	for node: Node in skeleton.get_children():
		var mesh_inst := node as MeshInstance3D
		if mesh_inst != null:
			to_remove.append(mesh_inst)
	for mesh_inst: MeshInstance3D in to_remove:
		mesh_inst.mesh = null
		mesh_inst.skin = null
		skeleton.remove_child(mesh_inst)
		mesh_inst.free()

	var body_inst := MeshInstance3D.new()
	body_inst.name = "ZombieBody"
	body_inst.mesh = bundle["body_mesh"] as ArrayMesh
	body_inst.skin = bundle["skin"] as Skin
	body_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	skeleton.add_child(body_inst)

	var sh_mesh := bundle["shadow_mesh"] as ArrayMesh
	if sh_mesh != null:
		var shadow_inst := MeshInstance3D.new()
		shadow_inst.name = "ZombieShadowMesh"
		shadow_inst.mesh = sh_mesh
		shadow_inst.skin = bundle["skin"] as Skin
		shadow_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shadow_inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		skeleton.add_child(shadow_inst)


func _apply_shadow_proxy_rules(persona: Node3D) -> void:
	for node: Node in persona.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := node as MeshInstance3D
		if mesh_inst == null:
			continue
		mesh_inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if mesh_inst.name == "ZombieShadowMesh":
			mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		else:
			mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func disable_corpse_shadows(persona: Node3D) -> void:
	if persona == null:
		return
	for node: Node in persona.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := node as MeshInstance3D
		if mesh_inst != null:
			mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mesh_inst.name == "ZombieShadowMesh":
				mesh_inst.visible = false


func setup(persona: Node3D, archetype: int) -> void:
	prepare_persona_meshes(persona, archetype)
	_disable_unused_modifiers(persona)
	_skeleton = persona.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton == null:
		return
	if archetype == 2:
		_attach_riot_helmet(_skeleton)
	_apply_shadow_proxy_rules(persona)
	_pose_modifier = ZombieBodyPose.new()
	_pose_modifier.name = "ZombieBodyPose"
	_pose_modifier.archetype = archetype
	_pose_modifier.phase = float(abs(persona.get_instance_id() % 97)) * 0.13
	_pose_modifier.bind_bones(_skeleton)
	_skeleton.add_child(_pose_modifier)


func update_pose(delta: float, move_weight: float, attack_weight: float, hit_twitch: float) -> void:
	if _pose_modifier == null:
		return
	var mod := _pose_modifier as ZombieBodyPose
	mod.move_weight = move_weight
	mod.attack_weight = attack_weight
	mod.hit_twitch = hit_twitch
	mod.phase += delta * (3.6 if mod.archetype == 1 else (1.8 if mod.archetype == 2 else 2.2))


func set_alive(is_alive: bool) -> void:
	if _pose_modifier != null:
		var mod := _pose_modifier as ZombieBodyPose
		mod.alive = is_alive
		mod.active = is_alive


func _attach_riot_helmet(skeleton: Skeleton3D) -> void:
	if skeleton.find_bone(&"Head") < 0:
		return
	_helmet_attachment = BoneAttachment3D.new()
	_helmet_attachment.name = "ZombieHelmetAttachment"
	_helmet_attachment.bone_name = &"Head"
	skeleton.add_child(_helmet_attachment)
	var helmet := HELMET_SCENE.instantiate() as Node3D
	helmet.name = "RiotHelmet"
	helmet.position = Vector3(0.0, 0.138, 0.012)
	helmet.rotation_degrees = Vector3(4.0, 0.0, 0.0)
	helmet.scale = Vector3.ONE * 1.03
	_helmet_attachment.add_child(helmet)


static func _apply_undead_materials(skeleton: Skeleton3D, archetype: int) -> void:
	var skin_tint := Color(0.56, 0.66, 0.52) if archetype == 0 else (Color(0.50, 0.56, 0.48) if archetype == 1 else Color(0.45, 0.54, 0.43))
	var cloth_tint := Color(0.52, 0.56, 0.52) if archetype == 0 else (Color(0.45, 0.46, 0.50) if archetype == 1 else Color(0.42, 0.44, 0.48))
	var eye_glow := Color(0.85, 1.0, 0.25) if archetype == 0 else Color(1.0, 0.24, 0.14)
	for node: Node in skeleton.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := node as MeshInstance3D
		if mesh_inst == null or mesh_inst.mesh == null:
			continue
		var is_skin := SKIN_NAMES.has(mesh_inst.name)
		for idx: int in mesh_inst.mesh.get_surface_count():
			var base_mat := mesh_inst.get_active_material(idx) as StandardMaterial3D
			if base_mat == null:
				continue
			var mat := base_mat.duplicate() as StandardMaterial3D
			var mat_name := base_mat.resource_name.to_lower()
			if "eyewhite" in mat_name:
				mat.albedo_color = Color(0.14, 0.04, 0.04)
				mat.roughness = 0.35
			elif "pupil" in mat_name:
				mat.albedo_color = eye_glow
				mat.emission_enabled = true
				mat.emission = eye_glow
				mat.emission_energy_multiplier = 2.6
				mat.roughness = 0.2
			elif is_skin or "skin" in mat_name:
				mat.albedo_color = mat.albedo_color * skin_tint
				mat.roughness = maxf(mat.roughness, 0.78)
			elif not ("glass" in mat_name or "clear" in mat_name):
				mat.albedo_color = mat.albedo_color * cloth_tint
				mat.roughness = maxf(mat.roughness, 0.85)
			mesh_inst.set_surface_override_material(idx, mat)
