class_name AR15MuzzleFlash
extends Node3D

const FLASH_DURATION := 0.052

var light_enabled := true
var _burst: Tween
var _light := OmniLight3D.new()


func _ready() -> void:
	_add_flare(1.0, Color(1.0, 0.31, 0.06, 0.90))
	_add_flare(0.63, Color(1.0, 0.86, 0.48, 0.96))
	_light.light_color = Color(1.0, 0.58, 0.24)
	_light.omni_range = 3.0
	add_child(_light)
	hide()


func burst(intensity: float = 1.0) -> void:
	clear()
	rotation.z += deg_to_rad(23.0)
	scale = Vector3(intensity, intensity, 1.0)
	_light.light_energy = 2.5 * intensity if light_enabled else 0.0
	show()
	_burst = create_tween().set_parallel(true)
	_burst.tween_property(self, "scale", Vector3(0.32 * intensity, 0.32 * intensity, 1.25), FLASH_DURATION)
	_burst.tween_property(_light, "light_energy", 0.0, FLASH_DURATION)
	_burst.chain().tween_callback(hide)


func clear() -> void:
	if _burst != null:
		_burst.kill()
	hide()


func _add_flare(size: float, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color

	# Crossed pointed silhouettes stay legible from the side and down the sights.
	var profile := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.035, 0.035), Vector2(0.10, 0.055),
		Vector2(0.033, 0.088), Vector2(0.015, 0.16), Vector2(0.0, 0.28),
		Vector2(-0.018, 0.15), Vector2(-0.031, 0.085), Vector2(-0.081, 0.073),
		Vector2(-0.033, 0.038),
	])
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for index in 3:
		var axis := Vector3.RIGHT.rotated(Vector3.BACK, index * PI / 3.0)
		for corner in profile.size():
			var a := profile[corner]
			var b := profile[(corner + 1) % profile.size()]
			mesh.surface_add_vertex(Vector3.FORWARD * 0.067 * size)
			mesh.surface_add_vertex((axis * a.x + Vector3.FORWARD * a.y) * size)
			mesh.surface_add_vertex((axis * b.x + Vector3.FORWARD * b.y) * size)
	var crown := Vector3.FORWARD * 0.064
	for index in 12:
		var a := _crown_point(index)
		var b := _crown_point(index + 1)
		mesh.surface_add_vertex(crown * size)
		mesh.surface_add_vertex((crown + a) * size)
		mesh.surface_add_vertex((crown + b) * size)
	mesh.surface_end()
	var flare := MeshInstance3D.new()
	flare.mesh = mesh
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flare)


func _crown_point(index: int) -> Vector3:
	var radius := 0.088 if index % 2 == 0 else 0.025
	return Vector3.RIGHT.rotated(Vector3.BACK, index * TAU / 12.0) * radius
