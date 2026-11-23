extends Path3D
## Follows a closed, clearance-checked lane in Auirel's public road network.

const OFFICE_WORKER := preload("res://assets/characters/office_worker/office_worker.glb")
const CRUISE_SPEED := 7.8
const CORNER_SPEED := 3.2

@export var start_offset := 20.0

@onready var car: StreetCar = $TrafficCar

var _length := 0.0
var _progress := 0.0
var _obstacle := KinematicCollision3D.new()


func _ready() -> void:
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		set_physics_process(false)
		return
	_length = curve.get_baked_length()
	var point := _point(start_offset)
	var heading := (_point(start_offset + 1.0) - point).normalized()
	car.place_on_road(Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.z)), point + Vector3.UP * 0.055))
	var driver := OFFICE_WORKER.instantiate() as Node3D
	StreetCarDriverPose.attach(car, driver)
	car.driver = driver
	car.start_engine()
	_progress = start_offset


func _physics_process(_delta: float) -> void:
	_progress = curve.get_closest_offset(to_local(car.global_position))
	var speed := maxf(0.0, car.forward_speed())
	var here := _point(_progress)
	var near := _point(_progress + 3.0)
	var far := _point(_progress + 7.0)
	var bend := (near - here).angle_to(far - near)
	var target_speed := lerpf(CRUISE_SPEED, CORNER_SPEED, clampf(bend / 0.56, 0.0, 1.0))
	var target := _point(_progress + 3.45 + speed * 0.32)
	var local := car.to_local(target)
	var turn := atan2(2.0 * StreetCar.WHEELBASE * local.x, Vector2(local.x, local.z).length_squared())
	var steer := clampf(turn / (StreetCar.MAX_STEERING * 0.86), -1.0, 1.0)
	# Sweep the actual chassis ahead and brake with clearance for people or cars.
	var probe_distance := 1.45 + speed * 1.02
	var swept := car.test_move(car.global_transform, car.global_basis.z * probe_distance, _obstacle, 0.02)
	if swept:
		target_speed = minf(target_speed, maxf(0.0, (_obstacle.get_travel().length() - 0.75) * 1.3))
	var difference := target_speed - speed
	car.set_drive(clampf(difference * 0.58, 0.0, 1.0), steer, difference < -0.58 or target_speed < 0.25)
	car.visuals.indicator = 0 if absf(turn) < 0.21 or target_speed < 0.25 else int(signf(turn))


func _point(distance: float) -> Vector3:
	return to_global(curve.sample_baked(fposmod(distance, _length), true))
