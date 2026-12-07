class_name PlayerBalaclava
extends RefCounted

const MASK_TIME := 0.64
const MASK_PULL_START := 0.22
const MASK_PULL_END := 0.45
const FOLD_HEIGHT := 1.58
const ORIGINAL_EYE_HEIGHT := 1.448
const ROBBER_MODEL := preload("res://assets/characters/heist_robber/heist_robber.glb")

static var _source_cloth: ArrayMesh
static var _fitted_cloth: Dictionary[Mesh, ArrayMesh] = {}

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


static func fit_to_avatar(model: Node3D, rig: Skeleton3D) -> PlayerBalaclava:
	var head_index := rig.find_bone(&"Head")
	var head_rest := rig.get_bone_global_rest(head_index)
	var eyes := model.find_child("CH_Eyes", true, false) as MeshInstance3D
	var head := model.find_child("CH_Head", true, false) as MeshInstance3D
	var eye_offset := eyes.mesh.get_aabb().get_center().y - ORIGINAL_EYE_HEIGHT
	if not _fitted_cloth.has(head.mesh):
		_fitted_cloth[head.mesh] = _fit_mesh(head_rest.affine_inverse(), eye_offset)
	var attachment := BoneAttachment3D.new()
	attachment.bone_idx = head_index
	rig.add_child(attachment)
	var cloth := MeshInstance3D.new()
	cloth.name = &"CH_BalaclavaDown"
	cloth.mesh = _fitted_cloth[head.mesh]
	attachment.add_child(cloth)
	var mask := PlayerBalaclava.new(cloth, null, head_rest)
	mask._eye_offset = eye_offset
	for part_name: String in ["CH_Hair", "CH_Cap"]:
		var part := model.find_child(part_name, true, false) as Node3D
		if part != null and part.visible:
			mask._headwear.append(part)
	return mask


static func _fit_mesh(head_inverse: Transform3D, eye_offset: float) -> ArrayMesh:
	if _source_cloth == null:
		var template := ROBBER_MODEL.instantiate()
		_source_cloth = (template.find_child("CH_BalaclavaDown", true, false) as MeshInstance3D).mesh as ArrayMesh
		template.free()
	var fitted := ArrayMesh.new()
	fitted.add_blend_shape(&"Rolled")
	fitted.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for surface: int in _source_cloth.get_surface_count():
		var arrays := _source_cloth.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var rolled := points.duplicate()
		for i: int in points.size():
			var point := points[i]
			point.x *= 1.065
			point.z *= 1.04
			var folded := fold_point(point)
			points[i] = head_inverse * (point + Vector3.UP * eye_offset)
			rolled[i] = head_inverse * (folded + Vector3.UP * eye_offset)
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
