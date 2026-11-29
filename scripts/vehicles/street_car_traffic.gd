extends Path3D
## Follows a closed, clearance-checked lane in Auirel's public road network.

const OFFICE_WORKER := preload("res://scenes/characters/office_worker.tscn")
const CRUISE_SPEED := 7.8
const CORNER_SPEED := 3.2

@export var start_offset := 20.0

@onready var car: StreetCar = $TrafficCar

var _progress := 0.0
var _obstacle := KinematicCollision3D.new()
var _driver: Node3D
var _driver_pose: StreetCarDriverPose


func _ready() -> void:
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		set_physics_process(false)
		return
	var point := _point(start_offset)
	var heading := (_point(start_offset + 1.0) - point).normalized()
	car.place_on_road(Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.z)), point + Vector3.UP * 0.055))
	_driver = OFFICE_WORKER.instantiate() as Node3D
	_driver_pose = StreetCarDriverPose.attach(car, _driver)
	var body := _driver.get_node("CollisionBody") as StaticBody3D
	body.collision_layer = 0
	body.collision_mask = 0
	_driver.died.connect(_on_driver_died)
	car.driver = _driver
	car.start_engine()
	_progress = start_offset


func _physics_process(_delta: float) -> void:
	_progress = curve.get_closest_offset(to_local(car.global_position))
	drive_lane(car, self, _progress, CRUISE_SPEED, _obstacle)


func _on_driver_died() -> void:
	_driver.keep_ragdoll_in_cabin(car)
	_driver_pose.active = false
	_driver_pose.queue_free()
	_driver.reparent(self, true)
	car.driver = null
	car.stop_engine()
	set_physics_process(false)


static func drive_lane(
	vehicle: StreetCar, lane: Path3D, progress: float, pace: float, obstacle: KinematicCollision3D, remaining: float = INF
) -> void:
	var speed := maxf(0.0, vehicle.forward_speed())
	var here := lane_point(lane, progress)
	var near := lane_point(lane, progress + 3.0)
	var far := lane_point(lane, progress + 7.0)
	var bend := (near - here).angle_to(far - near)
	var bend_weight := clampf(bend / 0.56, 0.0, 1.0)
	var long_chassis := clampf(inverse_lerp(StreetCar.WHEELBASE, 3.06, vehicle.wheelbase), 0.0, 1.0)
	var corner_speed := lerpf(CORNER_SPEED, 2.2, long_chassis)
	var target_speed := lerpf(pace, corner_speed, bend_weight)
	target_speed = minf(target_speed, maxf(0.0, (remaining - 0.6) * 1.30))
	# Longer cruisers follow the centerline more closely in tight turns.
	var lookahead := 3.45 + speed * 0.32 - 1.18 * bend_weight * long_chassis
	var target := lane_point(lane, progress + lookahead)
	var local := vehicle.to_local(target)
	var turn := atan2(2.0 * vehicle.wheelbase * local.x, Vector2(local.x, local.z).length_squared())
	var steer := clampf(turn / (StreetCar.MAX_STEERING * 0.86), -1.0, 1.0)
	# Sweep the actual chassis ahead and brake with clearance for people or cars.
	var probe_distance := 1.45 + speed * 1.02
	var swept := vehicle.test_move(vehicle.global_transform, vehicle.global_basis.z * probe_distance, obstacle, 0.02)
	if swept:
		var gap := obstacle.get_travel().length()
		var leader := obstacle.get_collider() as StreetCar
		if leader != null and leader.global_basis.z.dot(vehicle.global_basis.z) > 0.85 and leader.forward_speed() > 1.0:
			target_speed = minf(target_speed, maxf(0.0, leader.forward_speed() + (gap - 2.0 - 0.20 * speed) * 1.6))
		else:
			target_speed = minf(target_speed, maxf(0.0, (gap - 0.75) * 1.3))
	var difference := target_speed - speed
	vehicle.set_drive(clampf(difference * 0.58, 0.0, 1.0), steer, difference < -0.58 or target_speed < 0.25)
	vehicle.visuals.indicator = 0 if absf(turn) < 0.21 or target_speed < 0.25 else int(signf(turn))


func _point(distance: float) -> Vector3:
	return lane_point(self, distance)


static func lane_point(lane: Path3D, distance: float) -> Vector3:
	return lane.to_global(lane.curve.sample_baked(fposmod(distance, lane.curve.get_baked_length()), true))
