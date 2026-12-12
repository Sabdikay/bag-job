class_name PlayerBalaclava
extends RefCounted

const MASK_TIME := 0.64
const MASK_PULL_START := 0.22
const MASK_PULL_END := 0.45
const FOLD_HEIGHT := 1.58
const ORIGINAL_EYE_HEIGHT := 1.448
const ROBBER_MODEL := preload("res://assets/characters/heist_robber/heist_robber.glb")

static var _source_cloth: ArrayMesh
static var _fitted_cloth: Dictionary[Array, ArrayMesh] = {}

var _down: MeshInstance3D
var _up: MeshInstance3D
var _headwear: Array[Node3D] = []
var _head_rest: Transform3D
var _eye_offset := 0.0
var _elapsed := MASK_TIME
var _masked := false
var _start := 1.0
var _roll := 1.0


func _init(down: MeshInstance3D, up: MeshInstance3D, head_rest: Transform3D) -> void:
	_down = down
	_up = up
	_head_rest = head_rest
	set_mask(false)


static func fit_to_avatar(model: Node3D, rig: Skeleton3D, headwear: Array[Node3D] = []) -> PlayerBalaclava:
	var head_index := rig.find_bone(&"Head")
	var neck_index := rig.find_bone(&"Neck")
	var head_rest := rig.get_bone_global_rest(head_index)
	var neck_y := rig.get_bone_global_rest(neck_index).origin.y if neck_index >= 0 else head_rest.origin.y - 0.14
	var eyes := model.find_child("CH_Eyes", true, false) as MeshInstance3D
	var head := model.find_child("CH_Head", true, false) as MeshInstance3D
	var eye_offset := eyes.mesh.get_aabb().get_center().y - ORIGINAL_EYE_HEIGHT
	var collar := _measure_collar(model, neck_y, head_rest.origin.y)
	var cache_key: Array = [head.mesh, snappedf(collar.x, 0.002), snappedf(collar.y, 0.002)]
	if not _fitted_cloth.has(cache_key):
		_fitted_cloth[cache_key] = _fit_mesh(head_rest.affine_inverse(), eye_offset, head, collar)
	var attachment := BoneAttachment3D.new()
	attachment.bone_idx = head_index
	rig.add_child(attachment)
	var cloth := MeshInstance3D.new()
	cloth.name = &"CH_BalaclavaDown"
	cloth.mesh = _fitted_cloth[cache_key]
	attachment.add_child(cloth)
	if model is PlayerAvatarVisual:
		var visual := model as PlayerAvatarVisual
		if cloth not in visual.external_only_meshes:
			visual.external_only_meshes.append(cloth)
	var mask := PlayerBalaclava.new(cloth, null, head_rest)
	mask._eye_offset = eye_offset
	if not headwear.is_empty():
		for part: Node3D in headwear:
			if part != null and part.visible:
				mask._headwear.append(part)
	else:
		for part_name: String in ["CH_Hair", "CH_Cap"]:
			var part := model.find_child(part_name, true, false) as Node3D
			if part != null and part.visible:
				mask._headwear.append(part)
	return mask


static func _measure_collar(model: Node3D, neck_y: float, head_y: float) -> Vector2:
	var collar_top := neck_y + 0.08
	var inner_r := 0.105
	var candidates: Array[MeshInstance3D] = []
	if model is PlayerAvatarVisual:
		for mesh: MeshInstance3D in (model as PlayerAvatarVisual).upper_body_meshes:
			if is_instance_valid(mesh) and mesh.name != &"CH_Chain":
				candidates.append(mesh)
	else:
		for mesh_name: String in ["CH_TrackTop", "CH_Sweater", "CH_Hoodie", "CH_Hood", "CH_Vest", "CH_Jacket", "CH_Henley"]:
			var found := model.find_child(mesh_name, true, false) as MeshInstance3D
			if found != null:
				candidates.append(found)
	var top_found := 0.0
	var min_r := 999.0
	for mi: MeshInstance3D in candidates:
		if mi.mesh == null:
			continue
		for surface: int in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for v: Vector3 in verts:
				if v.y >= neck_y - 0.03 and v.y <= head_y + 0.04:
					var r := Vector2(v.x, v.z).length()
					if r > 0.068 and r < 0.21:
						top_found = maxf(top_found, v.y)
						min_r = minf(min_r, r)
	if top_found > neck_y:
		collar_top = top_found
	if min_r < 0.21:
		inner_r = min_r
	return Vector2(collar_top, inner_r)


static func _build_head_radius_bins(head: MeshInstance3D) -> Dictionary:
	const Y_BINS := 24
	const A_BINS := 24
	var aabb := head.mesh.get_aabb()
	var y0 := aabb.position.y
	var y1 := aabb.end.y
	var grid := PackedFloat32Array()
	grid.resize(Y_BINS * A_BINS)
	grid.fill(0.08)
	for surface: int in head.mesh.get_surface_count():
		var arr := head.mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			var y_idx := clampi(int(((v.y - y0) / maxf(y1 - y0, 0.01)) * Y_BINS), 0, Y_BINS - 1)
			var ang := fposmod(atan2(v.z, v.x), TAU)
			var a_idx := clampi(int((ang / TAU) * A_BINS), 0, A_BINS - 1)
			var r := Vector2(v.x, v.z).length()
			var idx := y_idx * A_BINS + a_idx
			grid[idx] = maxf(grid[idx], r)
	return {"y0": y0, "y1": y1, "y_bins": Y_BINS, "a_bins": A_BINS, "grid": grid}


static func _sample_head_radius(bins: Dictionary, point: Vector3) -> float:
	var y0: float = bins["y0"]
	var y1: float = bins["y1"]
	var y_bins: int = bins["y_bins"]
	var a_bins: int = bins["a_bins"]
	var grid: PackedFloat32Array = bins["grid"]
	var y_idx := clampi(int(((point.y - y0) / maxf(y1 - y0, 0.01)) * y_bins), 0, y_bins - 1)
	var ang := fposmod(atan2(point.z, point.x), TAU)
	var a_idx := clampi(int((ang / TAU) * a_bins), 0, a_bins - 1)
	return grid[y_idx * a_bins + a_idx]


static func _fit_mesh(head_inverse: Transform3D, eye_offset: float, head: MeshInstance3D,
		collar: Vector2) -> ArrayMesh:
	if _source_cloth == null:
		var template := ROBBER_MODEL.instantiate()
		_source_cloth = (template.find_child("CH_BalaclavaDown", true, false) as MeshInstance3D).mesh as ArrayMesh
		template.free()
	var head_bins := _build_head_radius_bins(head)
	var head_top_y := head.mesh.get_aabb().end.y
	var collar_top_y := collar.x
	var collar_inner_r := collar.y
	var fitted := ArrayMesh.new()
	fitted.add_blend_shape(&"Rolled")
	fitted.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for surface: int in _source_cloth.get_surface_count():
		var arrays := _source_cloth.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var rolled := points.duplicate()
		for i: int in points.size():
			var raw := points[i]
			var folded_raw := fold_point(raw)
			var fitted_pt := _conform_point(raw + Vector3.UP * eye_offset, head_bins,
				head_top_y, collar_top_y, collar_inner_r, true)
			var fitted_fold := _conform_point(folded_raw + Vector3.UP * eye_offset, head_bins,
				head_top_y, collar_top_y, collar_inner_r, false)
			points[i] = head_inverse * fitted_pt
			rolled[i] = head_inverse * fitted_fold
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_BONES] = null
		arrays[Mesh.ARRAY_WEIGHTS] = null
		var blend: Array = []
		blend.resize(Mesh.ARRAY_MAX)
		blend[Mesh.ARRAY_VERTEX] = rolled
		blend[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		blend[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
		fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [blend])
		fitted.surface_set_material(surface, _source_cloth.surface_get_material(surface))
	return fitted


static func _conform_point(world_pt: Vector3, head_bins: Dictionary, head_top_y: float,
		collar_top_y: float, collar_inner_r: float, tuck_neck: bool) -> Vector3:
	var pt := world_pt
	var xz := Vector2(pt.x, pt.z)
	var r := xz.length()
	# Fit cheeks/temples smoothly without inflating crown pole vertices or creating a topknot step.
	var radial_fit_mask := smoothstep(0.065, 0.105, r) * (1.0 - smoothstep(head_top_y - 0.085, head_top_y - 0.015, pt.y))
	if r > 0.008:
		var dir := xz / r
		var head_r := _sample_head_radius(head_bins, pt)
		var above_collar := smoothstep(collar_top_y - 0.03, collar_top_y + 0.06, pt.y)
		var snug_r := maxf(r * 1.042, head_r + 0.0065)
		var target_r := lerpf(r, snug_r, above_collar * radial_fit_mask)
		if tuck_neck:
			var skirt := 1.0 - smoothstep(collar_top_y - 0.055, collar_top_y + 0.045, pt.y)
			# Extend bottom skirt gently so deep collars (hoodies/jackets) never leave bare neck strips.
			var extend := 1.0 - smoothstep(collar_top_y - 0.09, collar_top_y - 0.01, pt.y)
			pt.y -= 0.045 * extend
			# Sample neck radius above hidden under-collar chest stubs so the hem stays tucked.
			var neck_ref_pt := Vector3(pt.x, maxf(pt.y, collar_top_y - 0.04), pt.z)
			head_r = _sample_head_radius(head_bins, neck_ref_pt)
			var inner_target := maxf(head_r + 0.004, clampf(collar_inner_r - 0.008, 0.082, 0.104))
			target_r = lerpf(target_r, minf(target_r, inner_target), skirt)
			target_r = maxf(target_r, head_r + 0.004)
		pt.x = dir.x * target_r
		pt.z = dir.y * target_r
	return pt


static func fold_point(point: Vector3) -> Vector3:
	if point.y >= FOLD_HEIGHT:
		return point
	var fold := smoothstep(1.35, FOLD_HEIGHT, point.y)
	var radius := 1.045 - 0.045 * fold
	var lift := 0.057 * smoothstep(0.025, 0.100, point.z) * (1.0 - fold)
	return Vector3(point.x * radius, lerpf(FOLD_HEIGHT, point.y, 0.14), point.z * radius + lift)


func set_mask(masked: bool, animate: bool = false) -> void:
	var target := 0.0 if masked else 1.0
	animate = animate and not is_equal_approx(_roll, target)
	_masked = masked
	_start = _roll
	_elapsed = 0.0 if animate else MASK_TIME
	if not animate:
		_show_roll(target)


func advance(delta: float) -> void:
	if _elapsed >= MASK_TIME:
		return
	_elapsed = minf(_elapsed + delta, MASK_TIME)
	_show_roll(lerpf(_start, 0.0 if _masked else 1.0, smoothstep(MASK_PULL_START, MASK_PULL_END, _elapsed)))


func hand_weight() -> float:
	return smoothstep(0.02, 0.22, _elapsed) * (1.0 - smoothstep(0.42, MASK_TIME, _elapsed))


func grab_in_head() -> Vector3:
	var height := lerpf(1.15, 1.52, _roll) + _eye_offset
	return _head_rest.affine_inverse() * Vector3(0.079, height, 0.102)


func _show_roll(roll: float) -> void:
	_roll = roll
	var rolled_up := is_equal_approx(roll, 1.0)
	if _up != null:
		_up.visible = rolled_up
	for part: Node3D in _headwear:
		part.visible = rolled_up
	_down.visible = not rolled_up
	_down.set_blend_shape_value(0, roll)
