class_name AuirelCrowdNavigation
extends Node
## Flat district walking grid sampled from real static and movable collision.

signal ready_for_crowd
const CELL := 0.4
const ORIGIN := Vector2(-43.0, -31.6)
const SIZE := Vector2i(201, 148)
var grid := AStarGrid2D.new()
var public_grid := AStarGrid2D.new()
var ready_to_walk: bool = false
var ignored: Array[RID] = []
var _query := PhysicsShapeQueryParameters3D.new()
var _ground := PhysicsRayQueryParameters3D.new()
var _heights: Dictionary = {}
var _moving_vehicles: Array[RID] = []


func build(player: CharacterBody3D) -> void:
	ignored = [player.get_rid()]
	for car: StreetCar in get_tree().get_nodes_in_group(StreetCar.VEHICLE_GROUP):
		_moving_vehicles.append(car.get_rid())
	for walking_grid: AStarGrid2D in [grid, public_grid]:
		walking_grid.region = Rect2i(Vector2i.ZERO, SIZE)
		walking_grid.cell_size = Vector2.ONE * CELL
		walking_grid.offset = ORIGIN
		walking_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		walking_grid.update()
	var volume := CylinderShape3D.new()
	volume.radius = 0.49
	volume.height = 1.55
	_query.shape = volume
	_query.collision_mask = 13
	_ground.collision_mask = 1
	var budget := 0
	for z: int in SIZE.y:
		for x: int in SIZE.x:
			_sample(Vector2i(x, z))
			budget += 1
			if budget >= 512:
				budget = 0
				await get_tree().physics_frame
	for z: int in SIZE.y:
		for x: int in SIZE.x:
			_guard_curb(Vector2i(x, z))
	ready_to_walk = true
	ready_for_crowd.emit()


func _sample(cell: Vector2i) -> void:
	var point := grid.get_point_position(cell)
	var space := (get_parent() as Node3D).get_world_3d().direct_space_state
	_ground.from = Vector3(point.x, 0.65, point.y)
	_ground.to = Vector3(point.x, -0.4, point.y)
	# Route surfaces stay stable as cars pass. Live shortcut sweeps still see cars.
	var exclusions := ignored + _moving_vehicles
	_ground.exclude = exclusions
	var ground := space.intersect_ray(_ground)
	var height := (ground.position as Vector3).y if not ground.is_empty() else -10.0
	_query.transform = Transform3D(Basis.IDENTITY, Vector3(point.x, height + 1.03, point.y))
	_query.exclude = exclusions
	var blocked := height < -0.1 or height > 0.3 or not space.intersect_shape(_query, 1).is_empty()
	grid.set_point_solid(cell, blocked)
	_heights[cell] = height
	grid.set_point_weight_scale(cell, 1.0 if height > 0.1 else 1.5)
	public_grid.set_point_solid(cell, blocked or not is_public(Vector3(point.x, height, point.y)))
	public_grid.set_point_weight_scale(cell, 1.0 if height > 0.1 else 1.5)


func is_public(point: Vector3) -> bool:
	# Main street, south pavement, front entry plaza, and both outer streets.
	# Excludes the rear courtyard, shop interior and both narrow side alleys.
	return (Rect2(-41.4, -4.16, 78.0, 16.76).has_point(Vector2(point.x, point.z))
		or Rect2(8.8, 12.0, 5.8, 3.2).has_point(Vector2(point.x, point.z))
		or Rect2(-8.0, -6.9, 13.0, 3.3).has_point(Vector2(point.x, point.z))
		or Rect2(-41.4, -30.4, 12.8, 57.0).has_point(Vector2(point.x, point.z))
		or Rect2(24.6, -30.4, 12.0, 57.0).has_point(Vector2(point.x, point.z)))


func _guard_curb(cell: Vector2i) -> void:
	# Flat grid adjacency must not invite a capsule up a vertical kerb.
	# The authored crossing ramps have gradual height changes and stay open.
	var height: float = _heights.get(cell, -10.0)
	if height < 0.1 or grid.is_point_solid(cell):
		return
	for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var next := cell + offset
		var next_height: float = _heights.get(next, -10.0)
		if next_height >= -0.1 and height - next_height > 0.1:
			grid.set_point_solid(cell, true)
			public_grid.set_point_solid(cell, true)
			return


func nearest(point: Vector3, public_only: bool = false) -> Vector3:
	if not point.is_finite():
		return Vector3.INF
	var cell := Vector2i(roundi((point.x - ORIGIN.x) / CELL), roundi((point.z - ORIGIN.y) / CELL))
	var best := Vector2i(-1, -1)
	var distance := INF
	var walking_grid := public_grid if public_only else grid
	for radius: int in range(0, 9):
		for z: int in range(cell.y - radius, cell.y + radius + 1):
			for x: int in range(cell.x - radius, cell.x + radius + 1):
				var candidate := Vector2i(x, z)
				if not walking_grid.is_in_boundsv(candidate) or walking_grid.is_point_solid(candidate):
					continue
				var d := Vector2(x - cell.x, z - cell.y).length_squared()
				if d < distance:
					distance = d
					best = candidate
		if best.x >= 0:
			break
	if best.x < 0:
		return Vector3.INF
	return _world_point(best)


func _world_point(cell: Vector2i) -> Vector3:
	var point := grid.get_point_position(cell)
	return Vector3(point.x, float(_heights.get(cell, 0.16)) + 0.005, point.y)


func path(from: Vector3, to: Vector3, public_only: bool = false, occupied := PackedVector3Array(),
		blocked_steps := PackedVector3Array()) -> PackedVector3Array:
	var walking_grid := public_grid if public_only else grid
	var temporary: Dictionary = {}
	# On a blocked replan, reserve nearby bodies as temporary obstacles. They
	# must not permanently corrupt either role's grid when they walk away.
	for occupant: Vector3 in occupied:
		var center := Vector2i(roundi((occupant.x - ORIGIN.x) / CELL), roundi((occupant.z - ORIGIN.y) / CELL))
		for z: int in range(center.y - 3, center.y + 4):
			for x: int in range(center.x - 3, center.x + 4):
				var cell := Vector2i(x, z)
				if not walking_grid.is_in_boundsv(cell) or walking_grid.is_point_solid(cell):
					continue
				var point := _world_point(cell)
				if point.distance_to(occupant) < 0.85 and point.distance_to(from) > 0.35:
					temporary[cell] = true
					walking_grid.set_point_solid(cell, true)
	for step: Vector3 in blocked_steps:
		var cell := Vector2i(roundi((step.x - ORIGIN.x) / CELL), roundi((step.z - ORIGIN.y) / CELL))
		if walking_grid.is_in_boundsv(cell) and not walking_grid.is_point_solid(cell):
			temporary[cell] = true
			walking_grid.set_point_solid(cell, true)
	var start := nearest(from, public_only)
	var end := nearest(to, public_only)
	var points := PackedVector3Array()
	if not start.is_finite() or not end.is_finite():
		for cell: Vector2i in temporary:
			walking_grid.set_point_solid(cell, false)
		return points
	var a := Vector2i(roundi((start.x - ORIGIN.x) / CELL), roundi((start.z - ORIGIN.y) / CELL))
	var b := Vector2i(roundi((end.x - ORIGIN.x) / CELL), roundi((end.z - ORIGIN.y) / CELL))
	for cell: Vector2i in walking_grid.get_id_path(a, b):
		points.append(_world_point(cell))
	for cell: Vector2i in temporary:
		walking_grid.set_point_solid(cell, false)
	return points


func refresh_near(point: Vector3) -> void:
	var cell := Vector2i(roundi((point.x - ORIGIN.x) / CELL), roundi((point.z - ORIGIN.y) / CELL))
	for z: int in range(cell.y - 6, cell.y + 7):
		for x: int in range(cell.x - 6, cell.x + 7):
			if grid.is_in_bounds(x, z):
				_sample(Vector2i(x, z))
	for z: int in range(cell.y - 5, cell.y + 6):
		for x: int in range(cell.x - 5, cell.x + 6):
			if grid.is_in_bounds(x, z):
				_guard_curb(Vector2i(x, z))


func segment_clear(from: Vector3, to: Vector3, public_only: bool = false) -> bool:
	# Swept shortcuts must obey the same route and curb boundaries as AStar.
	var walking_grid := public_grid if public_only else grid
	var count := maxi(1, ceili(from.distance_to(to) / (CELL * 0.5)))
	for index: int in range(1, count + 1):
		var point := from.lerp(to, float(index) / count)
		var cell := Vector2i(roundi((point.x - ORIGIN.x) / CELL), roundi((point.z - ORIGIN.y) / CELL))
		if not walking_grid.is_in_boundsv(cell) or walking_grid.is_point_solid(cell):
			return false
	_query.exclude = ignored
	_query.transform = Transform3D(Basis.IDENTITY, from + Vector3.UP * 1.03)
	_query.motion = to - from
	var result := (get_parent() as Node3D).get_world_3d().direct_space_state.cast_motion(_query)
	_query.motion = Vector3.ZERO
	return result[0] > 0.99
