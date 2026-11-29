class_name StreetCarCamera
extends Camera3D

enum View { CHASE, INTERIOR, BONNET }

var mode := View.CHASE
var _boom_distance := 0.0
var _orbit := 0.0
var _height := 0.0
var _shape_query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	cull_mask &= ~PlayerViewLayers.FIRST_PERSON
	var sphere := SphereShape3D.new()
	sphere.radius = 0.23
	_shape_query.shape = sphere
	_shape_query.collision_mask = 1 | 4


func switch_view() -> void:
	mode = ((int(mode) + 1) % View.size()) as View
	_boom_distance = 0.0
	_orbit = 0.0
	_height = 0.0


func orbit(motion: Vector2) -> void:
	if mode != View.BONNET:
		_orbit = clampf(_orbit - motion.x * 0.003, -1.28, 1.28)
		_height = clampf(_height + motion.y * 0.003, -0.42, 0.45)


func follow(car: StreetCar, delta: float) -> void:
	if mode == View.INTERIOR:
		cull_mask &= ~PlayerViewLayers.EXTERNAL_BODY
	else:
		cull_mask |= PlayerViewLayers.EXTERNAL_BODY
	match mode:
		View.CHASE:
			fov = 71.0
			var heading := Vector3(car.global_basis.z.x, 0, car.global_basis.z.z).normalized()
			var anchor := car.to_global(Vector3(0, 1.52, 0.04))
			var offset := -heading.rotated(Vector3.UP, _orbit) * 5.8 + Vector3.UP * (1.5 + _height * 3.0)
			_shape_query.exclude = [car.get_rid()]
			_shape_query.transform = Transform3D(Basis.IDENTITY, anchor)
			_shape_query.motion = offset
			var fractions := get_world_3d().direct_space_state.cast_motion(_shape_query)
			var fraction := fractions[0] if not fractions.is_empty() else 1.0
			var limit := maxf(0.4, offset.length() * fraction - 0.1)
			_boom_distance = minf(limit, move_toward(_boom_distance, limit, delta * 12.0)) if _boom_distance > 0.0 else limit
			global_position = anchor + offset.normalized() * _boom_distance
			look_at(anchor + heading * 1.8 - Vector3.UP * 0.15)
		View.INTERIOR:
			fov = 79.0
			var seat := car.visuals.seat.position
			_mount(car, seat + Vector3(0, 1.07, -0.24), Vector3(_height - 0.19, PI + _orbit, 0))
		View.BONNET:
			fov = 73.0
			_mount(car, Vector3(0, 1.18, 1.31), Vector3(-0.06, PI, 0))
	car.visuals.update_driver_mirrors(self if mode == View.INTERIOR else null)


func _mount(car: StreetCar, point: Vector3, angles: Vector3) -> void:
	global_transform = car.global_transform * Transform3D(Basis.from_euler(angles), point)
