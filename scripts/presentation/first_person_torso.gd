class_name FirstPersonTorso
extends MeshInstance3D
## The local camera sees the front of the avatar's actual garment from hem to chest.
## The hem follows the pelvis while the chest stays below and behind the eye in every stance.

static var _meshes: Dictionary[Array, ArrayMesh] = {}
var _rig: Skeleton3D
var _hips: int
var _hips_rest_inverse: Transform3D
var _hem_height: float
var _chest_height: float
var _garment_front_depth: float


static func from_garment(garment: MeshInstance3D, rig: Skeleton3D,
		overlay: MeshInstance3D = null) -> FirstPersonTorso:
	var torso := FirstPersonTorso.new()
	torso.name = "FirstPersonTorso"
	torso._rig = rig
	torso._hips = rig.find_bone(&"Hips")
	torso._hips_rest_inverse = rig.get_bone_global_rest(torso._hips).affine_inverse()
	# The garments are authored in skeleton rest space. Use the portion below
	# the armpits so the animated arms and the camera rig never draw twice.
	var armpit := rig.get_bone_global_rest(rig.find_bone(&"LeftUpperArm")).origin.y - 0.08
	var key: Array[Mesh] = [garment.mesh]
	if overlay != null:
		key.append(overlay.mesh)
	if not _meshes.has(key):
		var panels := ArrayMesh.new()
		_append_torso_panels(garment, armpit, panels)
		if overlay != null:
			_append_torso_panels(overlay, armpit, panels)
		_meshes[key] = panels
	torso.mesh = _meshes[key]
	var torso_aabb := torso.mesh.get_aabb()
	torso._hem_height = torso_aabb.position.y
	torso._chest_height = torso_aabb.end.y
	torso._garment_front_depth = torso_aabb.end.z
	torso.layers = PlayerViewLayers.FIRST_PERSON
	torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	torso.hide()
	rig.add_child(torso)
	return torso


func fit_to_eye(eye: Vector3, sprinting: bool = false) -> void:
	var pelvis := _rig.get_bone_global_pose(_hips) * _hips_rest_inverse
	var rig_eye := _rig.to_local(eye)
	var base_hem := pelvis * Vector3(0.0, _hem_height, 0.0)
	# Trim thick outerwear/vests when crouched close to high authored hips so legs and ground stay visible.
	var bulk := smoothstep(0.132, 0.165, _garment_front_depth)
	var tight_crouch := smoothstep(0.58, 0.42, rig_eye.y - base_hem.y) * bulk
	var hem_z := -0.014 if sprinting else lerpf(0.012, -0.018, tight_crouch)
	var hem := pelvis * Vector3(0.0, _hem_height, hem_z)
	# Keeping the cut edge behind the near field makes the zipper or knit run
	# continuously off the bottom of the view even at maximum downward pitch.
	var chest_offset := Vector3(0.0, lerpf(-0.075, -0.105, tight_crouch), lerpf(-0.30, -0.37, tight_crouch))
	var chest := rig_eye + chest_offset
	var along := (chest - hem) / (_chest_height - _hem_height)

	# Give the knit enough ease around the animated trousers as the hips roll.
	var cloth_width := lerpf(1.10, 0.96, tight_crouch)
	var cloth_depth := 1.10 if sprinting else lerpf(1.14, 0.88, tight_crouch)
	var cloth_basis := Basis(pelvis.basis.x * cloth_width, along, pelvis.basis.z * cloth_depth)
	transform = Transform3D(cloth_basis, hem - along * _hem_height)


static func _append_torso_panels(garment: MeshInstance3D, armpit: float, panels: ArrayMesh) -> void:
	for surface: int in garment.mesh.get_surface_count():
		var arrays := garment.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var panel := SurfaceTool.new()
		panel.begin(Mesh.PRIMITIVE_TRIANGLES)
		panel.set_material(garment.get_active_material(surface))
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var has_panel := false
		for i: int in range(0, indices.size(), 3):
			var a := indices[i]
			var b := indices[i + 1]
			var c := indices[i + 2]
			if maxf(vertices[a].y, maxf(vertices[b].y, vertices[c].y)) > armpit:
				continue
			has_panel = true
			for vertex: int in [a, b, c]:
				panel.set_normal(normals[vertex])
				panel.set_uv(uvs[vertex])
				panel.add_vertex(vertices[vertex])
		if has_panel:
			panel.index()
			panel.generate_tangents()
			panel.commit(panels)
