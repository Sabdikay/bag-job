class_name AuirelCrowdNavigation
extends Node
## Flat district walking grid sampled from real static and movable collision.

signal ready_for_crowd
const CELL := 0.4
const ORIGIN := Vector2(-29.0, -20.0)
const SIZE := Vector2i(134, 77)
var grid := AStarGrid2D.new()
var ready_to_walk: bool = false
var ignored: Array[RID] = []
var _query := PhysicsShapeQueryParameters3D.new()
var _ground := PhysicsRayQueryParameters3D.new()
var _heights: Dictionary = {}


func build(player: CharacterBody3D) -> void:
	ignored = [player.get_rid()]
	grid.region = Rect2i(Vector2i.ZERO, SIZE)
	grid.cell_size = Vector2.ONE * CELL
	grid.offset = ORIGIN
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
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
			if budget >= 256:
				budget = 0
				await get_tree().physics_frame
	ready_to_walk = true
	ready_for_crowd.emit()


func _sample(cell: Vector2i) -> void:
	var point := grid.get_point_position(cell)
	var space := (get_parent() as Node3D).get_world_3d().direct_space_state
	_ground.from = Vector3(point.x, 0.65, point.y)
	_ground.to = Vector3(point.x, -0.4, point.y)
	_ground.exclude = ignored
	var ground := space.intersect_ray(_ground)
	var height := (ground.position as Vector3).y if not ground.is_empty() else -10.0
	_query.transform = Transform3D(Basis.IDENTITY, Vector3(point.x, height + 1.03, point.y))
	_query.exclude = ignored
	var blocked := height < -0.1 or height > 0.3 or not space.intersect_shape(_query, 1).is_empty()
	grid.set_point_solid(cell, blocked)
	_heights[cell] = height
	grid.set_point_weight_scale(cell, 1.0 if height > 0.1 else 1.5)


func nearest(point: Vector3) -> Vector3:
	if not point.is_finite():
		return Vector3.INF
	var cell := Vector2i(roundi((point.x - ORIGIN.x) / CELL), roundi((point.z - ORIGIN.y) / CELL))
	var best := Vector2i(-1, -1)
	var distance := INF
	for radius: int in range(0, 9):
		for z: int in range(cell.y - radius, cell.y + radius + 1):
			for x: int in range(cell.x - radius, cell.x + radius + 1):
				var candidate := Vector2i(x, z)
				if not grid.is_in_boundsv(candidate) or grid.is_point_solid(candidate):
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


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start := nearest(from)
	var end := nearest(to)
	if not start.is_finite() or not end.is_finite():
		return PackedVector3Array()
	var a := Vector2i(roundi((start.x - ORIGIN.x) / CELL), roundi((start.z - ORIGIN.y) / CELL))
	var b := Vector2i(roundi((end.x - ORIGIN.x) / CELL), roundi((end.z - ORIGIN.y) / CELL))
	var points := PackedVector3Array()
	for cell: Vector2i in grid.get_id_path(a, b):
		points.append(_world_point(cell))
	return points


func refresh_near(point: Vector3) -> void:
	var cell := Vector2i(roundi((point.x - ORIGIN.x) / CELL), roundi((point.z - ORIGIN.y) / CELL))
	for z: int in range(cell.y - 6, cell.y + 7):
		for x: int in range(cell.x - 6, cell.x + 7):
			if grid.is_in_bounds(x, z):
				_sample(Vector2i(x, z))


func segment_clear(from: Vector3, to: Vector3) -> bool:
	_query.exclude = ignored
	_query.transform = Transform3D(Basis.IDENTITY, from + Vector3.UP * 1.03)
	_query.motion = to - from
	var result := (get_parent() as Node3D).get_world_3d().direct_space_state.cast_motion(_query)
	_query.motion = Vector3.ZERO
	return result[0] > 0.99
