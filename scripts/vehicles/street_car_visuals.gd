class_name StreetCarVisuals
extends Node3D
## Keeps imported mesh pivots and per-instance material overrides together.

signal door_closed

const SIDE_MIRROR := preload("res://scenes/vehicles/street_car_mirror.tscn")
const DOORS := ["FL", "FR", "RL", "RR"]
const COLORS := [
	Color(0.58, 0.81, 0.90), Color(0.62, 0.11, 0.11), Color(0.86, 0.79, 0.64),
	Color(0.17, 0.35, 0.24), Color(0.91, 0.68, 0.13), Color(0.93, 0.93, 0.90),
	Color(0.22, 0.24, 0.28), Color(0.88, 0.60, 0.66), Color(0.88, 0.45, 0.18),
	Color(0.66, 0.68, 0.70),
]
const COLOR_NAMES := ["Sky blue", "Burgundy", "Cream", "Forest green", "Gold", "Ivory", "Charcoal", "Rose", "Orange", "Silver"]
const MATERIALS := {
	"M_Paint": &"paint", "M_LightBrake": &"brake", "M_LightReverse": &"reverse",
	"M_LightHead": &"head", "M_LightTail": &"tail", "M_LightIndicator": &"signal",
}
const STEERING_RADIUS := 0.175

@export var replacement_model: PackedScene

@onready var model: Node3D = $StreetCar/StreetCar
var steering_wheel: Node3D
var seat: Node3D

var headlights_on := false
var indicator := 0
var hazards := false
var _doors: Dictionary[String, Node3D] = {}
var _door_angles: Dictionary[String, float] = {}
var _door_open: Dictionary[String, bool] = {}
var _mats: Dictionary[StringName, StandardMaterial3D] = {}
var _steering_basis: Basis
var _steering_angle := 0.0
var _blink := 0.0
var _mirrors: Array[StreetCarMirror] = []


func _ready() -> void:
	if replacement_model != null:
		var factory_model := model.get_parent()
		remove_child(factory_model)
		factory_model.queue_free()
		var imported := replacement_model.instantiate() as Node3D
		add_child(imported)
		model = imported.get_child(0) as Node3D
		_place_police_plates()
	steering_wheel = model.get_node("SteeringWheel")
	seat = model.get_node("Seat_Driver")
	_steering_basis = steering_wheel.basis
	for key: String in DOORS:
		_doors[key] = model.get_node("Door_" + key) as Node3D
		_door_angles[key] = 0.0
		_door_open[key] = false
	for child: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := child as MeshInstance3D
		for index: int in mesh_node.mesh.get_surface_count():
			var material := mesh_node.mesh.surface_get_material(index) as StandardMaterial3D
			if material == null or not MATERIALS.has(material.resource_name):
				continue
			var key: StringName = MATERIALS[material.resource_name]
			if key == &"signal":
				key = &"left" if "IndL" in mesh_node.name else &"right"
			if not _mats.has(key):
				_mats[key] = material.duplicate()
			mesh_node.set_surface_override_material(index, _mats[key])
	for key: String in ["FL", "FR"]:
		var side := 1.0 if key == "FL" else -1.0
		var mirror := SIDE_MIRROR.instantiate() as StreetCarMirror
		mirror.side = side
		if replacement_model == null:
			mirror.position = Vector3(side * 0.0987, 0.4161, -0.3155)
		else:
			_fit_police_mirror(_doors[key] as MeshInstance3D, mirror, side)
		_doors[key].add_child(mirror)
		_mirrors.append(mirror)
	update_motion(0.0, false, false, false, 0.0)


func _fit_police_mirror(door: MeshInstance3D, mirror: StreetCarMirror, side: float) -> void:
	var suv := seat.position.y > 0.35
	var center_y := 0.491 if suv else 0.512
	var face := mirror.mesh.duplicate() as QuadMesh
	face.size = Vector2(0.140, 0.074)
	mirror.mesh = face
	mirror.position = Vector3(side * (0.185 if suv else 0.183), center_y, -0.242)
	mirror.horizontal_face = true

	# Widen the original housing around the glass and keep its stem attached.
	var source := door.mesh as ArrayMesh
	var fitted := ArrayMesh.new()
	for index: int in source.get_surface_count():
		var arrays := source.surface_get_arrays(index)
		var material := source.surface_get_material(index)
		if material != null and material.resource_name == &"M_BlackTrim":
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for vertex: int in vertices.size():
				var point := vertices[vertex]
				var outward := side * point.x
				if outward <= 0.06 or absf(point.y - center_y) > 0.065 or point.z < -0.25 or point.z > -0.15:
					continue
				var blend := smoothstep(0.06, 0.11, outward)
				var height_scale := lerpf(1.0, 0.78, blend)
				point.x += side * maxf(0.0, outward - 0.10) * 0.8
				point.y = center_y + (point.y - center_y) * height_scale
				vertices[vertex] = point
				normals[vertex] = (normals[vertex] / Vector3(1.8 if outward > 0.10 else 1.0, height_scale, 1.0)).normalized()
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_NORMAL] = normals
		fitted.add_surface_from_arrays(source.surface_get_primitive_type(index), arrays)
		fitted.surface_set_material(index, material)
	door.mesh = fitted


func _place_police_plates() -> void:
	# The push bar covers the imported front plate, so mount the front plate to it.
	var driver_mount := model.get_node("Seat_Driver") as Node3D
	var suv := driver_mount.position.y > 0.35
	var bracket := MeshInstance3D.new()
	bracket.name = "FrontPlateBracket"
	var plate := BoxMesh.new()
	plate.size = Vector3(0.33, 0.11, 0.018)
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color(0.88, 0.87, 0.78)
	enamel.roughness = 0.55
	plate.material = enamel
	bracket.mesh = plate
	bracket.position = Vector3(0, 0.565 if suv else 0.485, 2.614 if suv else 2.569)
	add_child(bracket)
	$FrontPlate.position = bracket.position + Vector3.BACK * 0.0105
	$RearPlate.position = Vector3(0, 0.985 if suv else 0.820, -2.486 if suv else -2.437)
	$FrontPlate.rotation_degrees.x = 0.0
	$RearPlate.rotation_degrees.x = 0.0


func set_paint(index: int) -> void:
	if index >= 0 and _mats.has(&"paint"):
		_mats[&"paint"].albedo_color = COLORS[posmod(index, COLORS.size())]


func set_registration(value: String) -> void:
	$FrontPlate.text = value
	$RearPlate.text = value


func update_driver_mirrors(viewer: Camera3D) -> void:
	for mirror: StreetCarMirror in _mirrors:
		mirror.set_live(viewer != null and viewer.is_position_in_frustum(mirror.global_position))


func move_door(door: String, open: bool) -> void:
	_door_open[door] = open


func is_door_open(door: String) -> bool:
	return _door_open[door]


func doors_in_motion_or_open() -> bool:
	for door: String in DOORS:
		if _door_open[door] or absf(_door_angles[door]) > 0.005:
			return true
	return false


func update_motion(steering: float, braking: bool, reversing: bool, running: bool, delta: float) -> void:
	_steering_angle = clampf(-steering * 2.25, -1.12, 1.12)
	steering_wheel.basis = _steering_basis * Basis(Vector3.UP, _steering_angle)
	for door: String in DOORS:
		var angle := _door_angles[door]
		var target := deg_to_rad(66.0 * (-1.0 if door.ends_with("L") else 1.0)) if _door_open[door] else 0.0
		if angle == target:
			continue
		var next := move_toward(angle, target, delta * (2.18 if _door_open[door] else 2.8))
		_door_angles[door] = next
		_doors[door].rotation.y = next
		if is_zero_approx(next):
			door_closed.emit()
	_blink = fposmod(_blink + delta, 0.76) if hazards or indicator != 0 else 0.0
	var lit := _blink < 0.38
	_glow(&"brake", 4.8 if braking else 0.11)
	_glow(&"reverse", 3.9 if reversing else 0.0)
	_glow(&"head", 4.0 if headlights_on else 0.0)
	_glow(&"tail", 1.4 if headlights_on else (0.38 if running else 0.0))
	_glow(&"left", 4.2 if lit and (hazards or indicator > 0) else 0.05)
	_glow(&"right", 4.2 if lit and (hazards or indicator < 0) else 0.05)
	if $Headlights.visible != headlights_on:
		$Headlights.visible = headlights_on


func _glow(key: StringName, energy: float) -> void:
	var material := _mats[key]
	if not material.emission_enabled:
		material.emission_enabled = true
	if not is_equal_approx(material.emission_energy_multiplier, energy):
		material.emission_energy_multiplier = energy


func wheel_grip(side: float, angle: float = deg_to_rad(-12.0)) -> Transform3D:
	var direction := Vector3(side * cos(angle), 0, sin(angle))
	var tangent := Vector3(-side * sin(angle), 0, cos(angle))
	var local_grip := Transform3D(
		Basis(tangent, Vector3.UP, direction),
		direction * (STEERING_RADIUS + 0.024) + Vector3.UP * 0.050
	)
	return steering_wheel.global_transform * local_grip
