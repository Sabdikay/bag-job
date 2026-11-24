class_name AuirelAccountant
extends AuirelAmbientActor
## The authored chair transitions play before work or an alarm reaction.

enum SeatPhase { ON_FOOT, APPROACHING, SITTING, AT_DESK, PULLING_BACK, STANDING_UP }

const QUIET_TIME := 20.0

var workstation: AccountantWorkstation
var seat_phase := SeatPhase.ON_FOOT
var _chair_pullback := 1.0
var _pending_alarm := Vector3.INF
var _quiet_time := 0.0
var _approach_time := 0.0


func _ready() -> void:
	var settings := profile as AccountantProfile
	if not settings.workstation_path.is_empty():
		workstation = settings.get_node(settings.workstation_path) as AccountantWorkstation
		settings.authored_seat = workstation.chair
	super._ready()
	if workstation != null:
		persona._animation_player.animation_finished.connect(_on_seat_animation_finished)


func uses_public_routes() -> bool:
	return false


func _go_to(point: Vector3) -> void:
	if seat_phase == SeatPhase.AT_DESK and mode == &"routine" and _pending_seated:
		_arrive()
	else:
		super._go_to(point)


func _arrive() -> void:
	if workstation == null or mode != &"routine" or not _pending_seated or seat_phase != SeatPhase.ON_FOOT:
		super._arrive()
		return
	_moving = false
	velocity = Vector3.ZERO
	_face = workstation.global_basis.z
	add_collision_exception_with(workstation)
	add_collision_exception_with(workstation.chair)
	seat_phase = SeatPhase.APPROACHING
	_approach_time = 2.8
	_play(&"Walk")


func _physics_process(delta: float) -> void:
	if mode == &"dead" or persona.is_knocked_out() or persona.is_flash_blind():
		super._physics_process(delta)
		return
	if _was_flash_blind and seat_phase != SeatPhase.ON_FOOT:
		_was_flash_blind = false
		_play(current_action)
	if _was_knocked_out and seat_phase != SeatPhase.ON_FOOT:
		_release_seat()
		_start_stop(_stop_index)
	if _quiet_time > 0.0:
		_quiet_time = maxf(0.0, _quiet_time - delta)
		if _quiet_time == 0.0 and mode in [&"fear", &"flee"]:
			_start_stop(_stop_index)
	match seat_phase:
		SeatPhase.APPROACHING:
			_approach_chair(delta)
			return
		SeatPhase.SITTING, SeatPhase.STANDING_UP:
			return
		SeatPhase.PULLING_BACK:
			_update_chair(1.0, delta)
			if _chair_pullback == 1.0:
				seat_phase = SeatPhase.STANDING_UP
				_play(&"StandUp")
			return
		SeatPhase.AT_DESK:
			_update_chair(0.0, delta)
	super._physics_process(delta)


func _approach_chair(delta: float) -> void:
	var offset := workstation.chair.global_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	var heading := offset.normalized() if distance > 0.05 else _face
	var yaw := atan2(heading.x, heading.z)
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, 11.0 * delta))
	if distance <= 0.05 and absf(angle_difference(rotation.y, yaw)) <= 0.08:
		velocity = Vector3.ZERO
		remove_collision_exception_with(workstation.chair)
		_seat.set_seated(true)
		seat_phase = SeatPhase.SITTING
		_play(&"SitDown")
		return
	var speed := minf(profile.walk_speed, distance / delta) if distance > 0.05 else 0.0
	velocity = heading * speed + get_gravity() * delta
	move_and_slide()
	_approach_time -= delta
	if _approach_time <= 0.0:
		_release_seat()
		_play(&"Idle")
		_remaining = 2.0


func _update_chair(goal: float, delta: float) -> void:
	var amount := move_toward(_chair_pullback, goal, delta * 1.9)
	if amount != _chair_pullback:
		_chair_pullback = amount
		workstation.set_chair_pullback(amount)


func _on_seat_animation_finished(clip: StringName) -> void:
	var action := String(clip).trim_suffix("_runtime")
	if mode == &"dead" or persona.is_knocked_out():
		return
	if action == "SitDown" and seat_phase == SeatPhase.SITTING:
		seat_phase = SeatPhase.AT_DESK
		_play(_pending_clip)
		_remaining = _pending_seconds
		if _pending_alarm.is_finite():
			seat_phase = SeatPhase.PULLING_BACK
	elif action == "StandUp" and seat_phase == SeatPhase.STANDING_UP:
		var alarm := _pending_alarm
		_release_seat()
		if alarm.is_finite():
			super.react_to_shot(alarm)


func _release_seat() -> void:
	var was_approaching := seat_phase == SeatPhase.APPROACHING
	seat_phase = SeatPhase.ON_FOOT
	_pending_alarm = Vector3.INF
	_seat.set_seated(false)
	_chair_pullback = 1.0
	workstation.set_chair_pullback(1.0)
	remove_collision_exception_with(workstation)
	if was_approaching:
		remove_collision_exception_with(workstation.chair)


func react_to_shot(origin: Vector3) -> void:
	if mode == &"dead" or persona.is_knocked_out() or global_position.distance_to(origin) > 18.0:
		return
	_quiet_time = QUIET_TIME
	if seat_phase == SeatPhase.APPROACHING:
		_release_seat()
	if seat_phase == SeatPhase.ON_FOOT:
		super.react_to_shot(origin)
		return
	_stop_speaking()
	_pending_alarm = origin
	if seat_phase == SeatPhase.AT_DESK:
		seat_phase = SeatPhase.PULLING_BACK


func interact(actor: CharacterBody3D) -> bool:
	if seat_phase == SeatPhase.AT_DESK:
		if mode != &"routine" or _event_cooldown > 0.0 or not can_see_through_smoke(actor):
			return false
		_event_cooldown = 8.0
		_play(&"SitIdle")
		_remaining = 3.2
	elif seat_phase != SeatPhase.ON_FOOT or not super.interact(actor):
		return false
	say((profile as AccountantProfile).introduction)
	return true


func get_prompt() -> String:
	if mode == &"routine" and seat_phase == SeatPhase.AT_DESK and not persona.is_knocked_out():
		return "E — Talk to " + String(profile.display_name)
	return super.get_prompt() if seat_phase == SeatPhase.ON_FOOT else ""
