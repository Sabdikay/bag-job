class_name HeistRobberVisual
extends Node3D
## Fits the robber's clothing and animates the knitted mask over the face.

const MASK_TIME := 0.64
const MASK_PULL_START := 0.22
const MASK_PULL_END := 0.45
const MASK_FOLD_HEIGHT := 1.58
const FIRE_FRAME := 4.0 / 30.0
const GRENADE_PIN_FRAME := 8.0 / 30.0
const GRENADE_RELEASE_FRAME := 40.0 / 30.0
const TRACKSUIT_SHADER := preload("res://scripts/presentation/robber_tracksuit.gdshader")
const SleeveMesh := preload("res://scripts/presentation/robber_sleeve_mesh.gd")
static var _tracksuit_mesh: ArrayMesh
static var _head_mesh: ArrayMesh
static var _mask_mesh: ArrayMesh

@onready var _mask_up := find_child("CH_BalaclavaUp", true, false) as MeshInstance3D
@onready var _mask_down := find_child("CH_BalaclavaDown", true, false) as MeshInstance3D
var _mask_elapsed := MASK_TIME
var _mask_target := false
var _mask_start := 1.0
var _mask_roll := 1.0
var _head_rest_height: float


func _ready() -> void:
	var jacket := find_child("CH_TrackTop", true, false) as MeshInstance3D
	var skeleton := find_child("Skeleton3D", true, false) as Skeleton3D
	var head := find_child("CH_Head", true, false) as MeshInstance3D
	_head_rest_height = skeleton.get_bone_global_rest(skeleton.find_bone(&"Head")).origin.y
	if _tracksuit_mesh == null:
		_tracksuit_mesh = _prepare_jacket(jacket, skeleton)
		_head_mesh = _fit_headwear(head.mesh as ArrayMesh, false)
		_mask_mesh = _fit_headwear(_mask_down.mesh as ArrayMesh, true)
	jacket.mesh = _tracksuit_mesh
	head.mesh = _head_mesh
	_mask_down.mesh = _mask_mesh
	set_mask(false)


func set_mask(masked: bool, animate: bool = false) -> void:
	var roll_target := 0.0 if masked else 1.0
	animate = animate and not is_equal_approx(_mask_roll, roll_target)
	_mask_target = masked
	_mask_start = _mask_roll
	_mask_elapsed = 0.0 if animate else MASK_TIME
	if not animate:
		_show_mask_roll(roll_target)


func advance_mask(delta: float) -> void:
	if _mask_elapsed >= MASK_TIME:
		return
	_mask_elapsed = minf(_mask_elapsed + delta, MASK_TIME)
	_show_mask_roll(lerpf(_mask_start, 0.0 if _mask_target else 1.0,
		smoothstep(MASK_PULL_START, MASK_PULL_END, _mask_elapsed)))


func mask_hand_weight() -> float:
	return smoothstep(0.02, 0.22, _mask_elapsed) * (1.0 - smoothstep(0.42, MASK_TIME, _mask_elapsed))


func mask_grab_in_head() -> Vector3:
	return Vector3(0.079, lerpf(1.15, 1.52, _mask_roll) - _head_rest_height, 0.102)


func _show_mask_roll(roll: float) -> void:
	_mask_roll = roll
	_mask_up.visible = is_equal_approx(roll, 1.0)
	_mask_down.visible = not _mask_up.visible
	_mask_down.set_blend_shape_value(0, roll)


static func _fit_headwear(source: ArrayMesh, rolling_mask: bool) -> ArrayMesh:
	var fitted := ArrayMesh.new()
	if rolling_mask:
		fitted.add_blend_shape(&"Rolled")
		fitted.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for surface: int in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index: int in vertices.size():
			var point := vertices[index]
			# Tuck the skin and mask hem inside the existing raised jacket collar.
			var neck_scale := lerpf(0.76, 1.0, smoothstep(1.18, 1.32, point.y))
			point.x *= neck_scale
			point.z *= neck_scale
			if rolling_mask and absf(point.x) > 0.098:
				# Fit the bulge to the imported ear instead of widening the whole side panel.
				var ear := Vector2((point.y - 1.411) / 0.052, (point.z + 0.019) / 0.050)
				var inset := 0.007 * (1.0 - smoothstep(0.62, 1.65, ear.length()))
				var cloth_edge := absf(point.x) - inset
				if ear.length_squared() < 1.0:
					var ear_fit := 0.120 + 0.022 * sqrt(1.0 - ear.length_squared())
					cloth_edge = lerpf(maxf(cloth_edge, ear_fit), cloth_edge, smoothstep(0.91, 1.0, ear.length()))
				point.x = signf(point.x) * cloth_edge
			vertices[index] = point
		arrays[Mesh.ARRAY_VERTEX] = vertices
		var blends: Array[Array] = []
		if rolling_mask:
			var rolled := vertices.duplicate()
			for index: int in rolled.size():
				var point := rolled[index]
				if point.y < MASK_FOLD_HEIGHT:
					var fold := smoothstep(1.35, MASK_FOLD_HEIGHT, point.y)
					var radius := 1.045 - 0.045 * fold
					var lift := 0.057 * smoothstep(0.025, 0.100, point.z) * (1.0 - fold)
					rolled[index] = Vector3(point.x * radius,
						lerpf(MASK_FOLD_HEIGHT, point.y, 0.14), point.z * radius + lift)
			var blend: Array = []
			blend.resize(Mesh.ARRAY_MAX)
			blend[Mesh.ARRAY_VERTEX] = rolled
			blend[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
			blend[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
			blends.append(blend)
		var flags := source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		fitted.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, blends, {}, flags)
		fitted.surface_set_material(surface, source.surface_get_material(surface))
	return fitted


static func _prepare_jacket(top: MeshInstance3D, skeleton: Skeleton3D) -> ArrayMesh:
	var source := top.mesh as ArrayMesh
	var jacket := ArrayMesh.new()
	var stripe: BaseMaterial3D
	var tricot: BaseMaterial3D
	var sleeve_cloth: ShaderMaterial
	var cuffs: BaseMaterial3D
	for surface: int in source.get_surface_count():
		var material := source.surface_get_material(surface) as BaseMaterial3D
		if material.resource_name == "M_TrackStripe":
			stripe = material
			break
	for surface: int in source.get_surface_count():
		var original := source.surface_get_material(surface) as BaseMaterial3D
		if original == stripe:
			continue
		var arrays := source.surface_get_arrays(surface)
		var flags := source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		if original.resource_name == "M_Tricot" and stripe != null:
			tricot = original
			sleeve_cloth = _jacket_material(original, stripe)
			arrays[Mesh.ARRAY_INDEX] = _torso_indices(arrays)
		elif original.resource_name == "M_TrackRib":
			cuffs = original
			arrays[Mesh.ARRAY_INDEX] = _torso_indices(arrays)
		jacket.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, [], {}, flags)
		jacket.surface_set_material(jacket.get_surface_count() - 1, original)
	var binds := SleeveMesh.arm_binds(top.skin, skeleton)
	_add_collar_facing(jacket, tricot, binds[&"Neck"])
	var sleeves := SleeveMesh.build(skeleton, binds, sleeve_cloth, cuffs)
	for surface: int in sleeves.get_surface_count():
		jacket.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sleeves.surface_get_arrays(surface), [],
			{}, SleeveMesh.CUSTOM_REST_FORMAT)
		jacket.surface_set_material(jacket.get_surface_count() - 1, sleeves.surface_get_material(surface))
	return jacket


static func _add_collar_facing(jacket: ArrayMesh, cloth: BaseMaterial3D, neck_bind: int) -> void:
	# Back the gap between the standing collar and its rolled lip with cloth
	# that follows the neck as the outer jacket shifts with the shoulders.
	var facing := CylinderMesh.new()
	facing.top_radius = 0.103
	facing.bottom_radius = 0.106
	facing.height = 0.080
	facing.radial_segments = 48
	facing.rings = 0
	facing.cap_top = false
	facing.cap_bottom = false
	var arrays := facing.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for index: int in vertices.size():
		vertices[index].x *= 1.10
		vertices[index].y += 1.180
		bones.append_array([neck_bind, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	jacket.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	jacket.surface_set_material(jacket.get_surface_count() - 1, cloth)


static func _torso_indices(arrays: Array) -> PackedInt32Array:
	# The kit's sleeve tubes, shoulder caps and cuffs are separate mesh islands.
	# Weld split UV vertices for this classification so complete islands can be replaced.
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var parents := PackedInt32Array()
	parents.resize(vertices.size())
	var welded: Dictionary[Vector3i, int] = {}
	for index: int in vertices.size():
		var point := Vector3i((vertices[index] * 100000.0).round())
		parents[index] = welded.get_or_add(point, index)
	for face: int in range(0, indices.size(), 3):
		var root := _island_root(parents, indices[face])
		for corner: int in [1, 2]:
			parents[_island_root(parents, indices[face + corner])] = root
	var arm_islands: Dictionary[int, bool] = {}
	for index: int in vertices.size():
		if absf(vertices[index].x) > 0.20:
			arm_islands[_island_root(parents, index)] = true
	var kept := PackedInt32Array()
	for face: int in range(0, indices.size(), 3):
		if not arm_islands.has(_island_root(parents, indices[face])):
			kept.append_array([indices[face], indices[face + 1], indices[face + 2]])
	return kept


static func _island_root(parents: PackedInt32Array, index: int) -> int:
	var root := index
	while parents[root] != root:
		parents[root] = parents[parents[root]]
		root = parents[root]
	return root


static func _jacket_material(cloth: BaseMaterial3D, stripe: BaseMaterial3D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.resource_name = "RobberTrackCloth"
	material.shader = TRACKSUIT_SHADER
	material.set_shader_parameter(&"cloth_albedo", cloth.albedo_texture)
	material.set_shader_parameter(&"cloth_normal", cloth.normal_texture)
	material.set_shader_parameter(&"cloth_roughness", cloth.roughness_texture)
	material.set_shader_parameter(&"cloth_normal_strength", cloth.normal_scale)
	material.set_shader_parameter(&"cloth_specular", cloth.metallic_specular)
	material.set_shader_parameter(&"stripe_color", stripe.albedo_color)
	material.set_shader_parameter(&"stripe_roughness", stripe.roughness)
	material.set_shader_parameter(&"z_clip_scale", 1.0)
	return material
