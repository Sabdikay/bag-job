class_name AuirelPoliceDispatch
extends Node3D
## Converts a player gunfire report into one radio call and assigns a cruiser.

const SEDAN := preload("res://assets/vehicles/police/police_sedan.glb")
const SUV := preload("res://assets/vehicles/police/police_suv.glb")
const SEDAN_CREW := [
	["Becker", preload("res://assets/characters/police/police_rookie.glb"), 1.851, 0.376],
	["Reyes", preload("res://assets/characters/police/police_female.glb"), 1.710, 0.344],
	["Hale", preload("res://assets/characters/police/police_patrolman.glb"), 1.858, 0.393],
]
const SUV_CREW := [
	["Doyle", preload("res://assets/characters/police/police_sergeant.glb"), 1.825, 0.359],
	["Novak", preload("res://assets/characters/police/police_tactical.glb"), 1.958, 0.420],
	["Vargas", preload("res://assets/characters/police/police_tactical2.glb"), 1.857, 0.385],
]

var units: Array[AuirelPoliceUnit] = []
var assignment: AuirelPoliceUnit
var calls_sent := 0
var _population: Node3D
var _report_at := Vector3.INF
var _suspect: CharacterBody3D
var _radio_delay := 0.0


func _ready() -> void:
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		set_physics_process(false)
		return
	_population = get_node("../Population")
	if not _population.ready_to_live:
		await _population.population_ready
	for variant: int in 2:
		var unit := AuirelPoliceUnit.new()
		unit.name = "SedanPatrol" if variant == 0 else "SUVPatrol"
		unit.lane = get_node("../Vehicles/DistrictLane") as Path3D
		unit.navigation = _population.navigation
		add_child(unit)
		unit.setup(SEDAN if variant == 0 else SUV, variant == 1,
			SEDAN_CREW if variant == 0 else SUV_CREW,
			unit.lane.curve.get_baked_length() - 13.0 if variant == 0 else 74.0)
		units.append(unit)
	_population.gunfire_reported.connect(report)


func report(point: Vector3, suspect: CharacterBody3D) -> void:
	if not point.is_finite() or not is_instance_valid(suspect) or suspect._is_dead:
		return
	if is_instance_valid(assignment):
		if assignment.state in [AuirelPoliceUnit.State.DRIVE_TO_CALL, AuirelPoliceUnit.State.EXITING, AuirelPoliceUnit.State.ON_SCENE]:
			assignment.report_update(point, suspect)
			return
		assignment = null
	_suspect = suspect
	if not _report_at.is_finite():
		var security := _population.actors.get(&"security") as AuirelAmbientActor
		if not _radio_request(security, point, 48.0):
			var officer := _population.actors.get(&"officer") as AuirelAmbientActor
			if not _radio_request(officer, point, 30.0):
				# A city report still reaches patrol when the shop guard is unavailable.
				_radio_request(_population.actors.get(&"detective"), point, 24.0)
		_radio_delay = 1.25
	_report_at = point


func _radio_request(actor: AuirelAmbientActor, point: Vector3, radius: float) -> bool:
	if not is_instance_valid(actor) or actor.mode == &"dead" or actor.persona.is_knocked_out() or actor.persona.is_flash_blind():
		return false
	if actor.global_position.distance_to(point) > radius:
		return false
	actor.report_gunfire_on_radio(point)
	return true


func _physics_process(delta: float) -> void:
	if not _report_at.is_finite():
		return
	_radio_delay = maxf(0.0, _radio_delay - delta)
	if _radio_delay > 0.0:
		return
	var candidate: AuirelPoliceUnit
	var plan := Vector2(0.0, INF)
	for unit: AuirelPoliceUnit in units:
		if unit.can_dispatch():
			var route := unit.plan_stop(_report_at)
			if route.y < plan.y:
				candidate = unit
				plan = route
	if candidate == null:
		_radio_delay = 1.0
		return
	assignment = candidate
	calls_sent += 1
	assignment.answer_call(_report_at, _suspect, plan.x)
	_report_at = Vector3.INF
