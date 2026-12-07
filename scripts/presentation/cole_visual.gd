class_name ColeVisual
extends AnimatedPlayerVisual
## Cole's wardrobe and seated animations.

const CRUISE_SPEED := 35.0 / 3.6
const CRUISE_DELAY := 2.0
static var _fitted_wardrobe: Dictionary[Mesh, ArrayMesh] = {}
var _straight_drive_time := 0.0


func _ready() -> void:
	super._ready()
	_fit_under_jacket(torso_overlay)
	_fit_under_jacket(find_child("CH_Head", true, false) as MeshInstance3D)
	_soften_material(garment, 0.84, 0.11, [&"M_JacketLeather", &"M_JacketBack", &"M_JacketLining"])
	_soften_material(garment, 0.88, 0.16, [&"M_JacketRib"])
	_soften_material(find_child("CH_Hands", true, false) as MeshInstance3D, 0.68, 0.22,
		[&"M_GloveLeather", &"M_Skin"])


func _fit_under_jacket(part: MeshInstance3D) -> void:
	var source := part.mesh as ArrayMesh
	if not _fitted_wardrobe.has(source):
		var fitted := ArrayMesh.new()
		for surface: int in source.get_surface_count():
			var arrays := source.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for index: int in vertices.size():
				var point := vertices[index]
				if part == torso_overlay:
					# Keep the button placket in the jacket's V. Recess cloth
					# beneath the sleeves where the layers move independently.
					var opening := 0.016 + 0.34 * maxf(0.0, point.y - 1.23)
					var exposed := 1.0 - smoothstep(opening, opening + 0.019, absf(point.x))
					exposed *= smoothstep(1.19, 1.23, point.y) * smoothstep(0.055, 0.105, point.z)
					point.x *= lerpf(0.68, 1.0, exposed)
					point.z *= lerpf(0.46, 1.0, exposed)
				else:
					# Only fit the neck under the standing collar.
					var neck_scale := lerpf(0.68, 1.0, smoothstep(1.36, 1.44, point.y))
					point.x *= neck_scale
					point.z *= neck_scale
				vertices[index] = point
			arrays[Mesh.ARRAY_VERTEX] = vertices
			var flags := source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			fitted.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, [], {}, flags)
			fitted.surface_set_material(surface, source.surface_get_material(surface))
		_fitted_wardrobe[source] = fitted
	part.mesh = _fitted_wardrobe[source]


func start_driving() -> void:
	_straight_drive_time = 0.0
	super.start_driving()


func update_driving_pose(speed: float, steering: float, delta: float) -> StringName:
	if speed >= CRUISE_SPEED and absf(steering) <= 0.10:
		_straight_drive_time += delta
	else:
		_straight_drive_time = 0.0
	var clip := &"Drive"
	if speed < -0.5:
		clip = &"Reverse"
	elif _straight_drive_time >= CRUISE_DELAY:
		clip = &"DriveCruise"
	if animator.current_animation != clip:
		animator.play(clip, 0.22)
	return clip
