class_name HeistRobberVisual
extends Node3D
## Applies the robber's tracksuit and switches the two skinned balaclava meshes.

const MASK_TIME := 0.64
const MASK_SWAP_TIME := 0.34
const FIRE_FRAME := 4.0 / 30.0
const GRENADE_PIN_FRAME := 8.0 / 30.0
const GRENADE_RELEASE_FRAME := 40.0 / 30.0
const TRACKSUIT_SHADER := preload("res://scripts/presentation/robber_tracksuit.gdshader")
const SleeveMesh := preload("res://scripts/presentation/robber_sleeve_mesh.gd")
static var _tracksuit_mesh: ArrayMesh

@onready var _mask_up := find_child("CH_BalaclavaUp", true, false) as MeshInstance3D
@onready var _mask_down := find_child("CH_BalaclavaDown", true, false) as MeshInstance3D
var _mask_elapsed := MASK_TIME
var _mask_target := false


func _ready() -> void:
	var jacket := find_child("CH_TrackTop", true, false) as MeshInstance3D
	if _tracksuit_mesh == null:
		var skeleton := find_child("Skeleton3D", true, false) as Skeleton3D
		_tracksuit_mesh = _prepare_jacket(jacket, skeleton)
	jacket.mesh = _tracksuit_mesh
	set_mask(false)


func set_mask(masked: bool, animate: bool = false) -> void:
	animate = animate and _mask_down.visible != masked
	_mask_target = masked
	_mask_elapsed = 0.0 if animate else MASK_TIME
	if not animate:
		_show_mask(masked)


func advance_mask(delta: float) -> void:
	if _mask_elapsed >= MASK_TIME:
		return
	_mask_elapsed = minf(_mask_elapsed + delta, MASK_TIME)
	if _mask_elapsed >= MASK_SWAP_TIME:
		_show_mask(_mask_target)


func mask_hand_weight() -> float:
	return smoothstep(0.02, 0.22, _mask_elapsed) * (1.0 - smoothstep(0.42, MASK_TIME, _mask_elapsed))


func mask_grab_in_head() -> Vector3:
	var pull := smoothstep(0.23, 0.40, _mask_elapsed)
	var height := lerpf(0.188, 0.095, pull) if _mask_target else lerpf(0.095, 0.188, pull)
	return Vector3(0.085, height, 0.15)


func _show_mask(masked: bool) -> void:
	_mask_up.visible = not masked
	_mask_down.visible = masked


static func _prepare_jacket(top: MeshInstance3D, skeleton: Skeleton3D) -> ArrayMesh:
	var source := top.mesh as ArrayMesh
	var jacket := ArrayMesh.new()
	var stripe: BaseMaterial3D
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
			sleeve_cloth = _jacket_material(original, stripe)
			arrays[Mesh.ARRAY_INDEX] = _torso_indices(arrays)
		elif original.resource_name == "M_TrackRib":
			cuffs = original
			arrays[Mesh.ARRAY_INDEX] = _torso_indices(arrays)
		jacket.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, [], {}, flags)
		jacket.surface_set_material(jacket.get_surface_count() - 1, original)
	var sleeves := SleeveMesh.build(skeleton, SleeveMesh.arm_binds(top.skin, skeleton), sleeve_cloth, cuffs)
	for surface: int in sleeves.get_surface_count():
		jacket.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sleeves.surface_get_arrays(surface), [],
			{}, SleeveMesh.CUSTOM_REST_FORMAT)
		jacket.surface_set_material(jacket.get_surface_count() - 1, sleeves.surface_get_material(surface))
	return jacket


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
