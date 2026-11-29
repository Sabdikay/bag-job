class_name AuirelAccountant
extends AuirelAmbientActor
## Office staff use the map's movable office furniture and the boss's seating controller.

enum SeatPhase { ON_FOOT, SITTING, AT_DESK, STANDING_UP }

const QUIET_TIME := 20.0

var desk: PhysicsBody3D
var seat_phase := SeatPhase.ON_FOOT
var _pending_alarm := Vector3.INF
var _quiet_time := 0.0
var _keyboard: Node3D
var _typing_hands: Array[SkeletonIK3D] = []


func _ready() -> void:
	var settings := profile as AccountantProfile
	if not settings.desk_path.is_empty():
		desk = settings.get_node(settings.desk_path) as PhysicsBody3D
	super._ready()
	if _seat != null:
		persona._animation_player.animation_finished.connect(_on_seat_animation_finished)
	if not settings.keyboard_path.is_empty():
		_keyboard = desk.get_node(settings.keyboard_path) as Node3D
		_setup_typing_hands()


func _setup_typing_hands() -> void:
	var skeleton := persona.find_child("Skeleton3D", true, false) as Skeleton3D
	for side: String in ["Left", "Right"]:
		var hand := SkeletonIK3D.new()
		hand.root_bone = StringName(side + "UpperArm")
		hand.tip_bone = StringName(side + "Hand")
		hand.override_tip_basis = false
		hand.use_magnet = true
		hand.influence = 0.0
		skeleton.add_child(hand)
		_typing_hands.append(hand)
		hand.start()


func _process(delta: float) -> void:
	if _typing_hands.is_empty():
		return
	var typing: bool = seat_phase == SeatPhase.AT_DESK and current_action == &"Type" \
		and mode == &"routine" and not persona.is_knocked_out()
	for index: int in _typing_hands.size():
		var hand := _typing_hands[index]
		hand.influence = move_toward(hand.influence, 1.0 if typing else 0.0, delta * 6.0)
		if hand.influence == 0.0:
			continue
		var side := 1.0 if index == 0 else -1.0
		var phase: float = persona._animation_player.current_animation_position * 13.0 + index * PI
		var movement := Vector3(sin(phase) * 0.008, absf(sin(phase)) * 0.008, 0.0)
		var wrist := _keyboard.to_global(Vector3(-side * 0.085, 0.051, 0.083) + movement)
		hand.target = Transform3D(Basis.IDENTITY, wrist)
		var skeleton := hand.get_parent() as Skeleton3D
		hand.magnet = skeleton.to_local(persona.to_global(Vector3(side * 0.26, 0.65, 0.02)))


func uses_public_routes() -> bool:
	return false


func _go_to(point: Vector3) -> void:
	if seat_phase == SeatPhase.AT_DESK and mode == &"routine" and _pending_seated:
		_arrive()
	else:
		super._go_to(point)


func _arrive() -> void:
	if _seat == null or mode != &"routine" or not _pending_seated:
		super._arrive()
		return
	if seat_phase == SeatPhase.AT_DESK:
		super._arrive()
		return
	_moving = false
	velocity = Vector3.ZERO
	if not _furniture_is_in_place():
		_play(&"Idle")
		_remaining = 3.0
		return
	_face = _seat.chair.global_basis.z
	_seat.desk = desk
	_seat.set_seated(true)
	seat_phase = SeatPhase.SITTING
	_play(&"SitDown")


func _furniture_is_in_place() -> bool:
	var chair := _seat.chair as CarryableLoot
	return chair._holder == null and global_position.distance_to(chair.global_position) < 2.0 \
		and chair.global_basis.y.dot(Vector3.UP) > 0.95 \
		and chair.global_position.distance_to(desk.global_position) < 1.7 \
		and chair.global_basis.z.dot(chair.global_position.direction_to(desk.global_position)) > 0.8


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
	if seat_phase in [SeatPhase.SITTING, SeatPhase.STANDING_UP]:
		return
	if seat_phase == SeatPhase.AT_DESK and not _furniture_is_in_place():
		_stand_up()
		return
	super._physics_process(delta)


func _on_seat_animation_finished(clip: StringName) -> void:
	var action := String(clip).trim_suffix("_runtime")
	if mode == &"dead" or persona.is_knocked_out():
		return
	if action == "SitDown" and seat_phase == SeatPhase.SITTING:
		seat_phase = SeatPhase.AT_DESK
		if _pending_alarm.is_finite():
			_stand_up()
		else:
			_arrive()
	elif action == "StandUp" and seat_phase == SeatPhase.STANDING_UP:
		var alarm := _pending_alarm
		_release_seat()
		if alarm.is_finite():
			super.react_to_shot(alarm)
		else:
			_play(&"Idle")
			_remaining = 3.0


func _stand_up() -> void:
	seat_phase = SeatPhase.STANDING_UP
	_play(&"StandUp")


func _release_seat() -> void:
	seat_phase = SeatPhase.ON_FOOT
	_pending_alarm = Vector3.INF
	_seat.set_seated(false)


func react_to_shot(origin: Vector3, noise_scale: float = 1.0) -> void:
	if mode == &"dead" or persona.is_knocked_out() or global_position.distance_to(origin) > 18.0:
		return
	_quiet_time = QUIET_TIME
	if seat_phase == SeatPhase.ON_FOOT:
		super.react_to_shot(origin, noise_scale)
		return
	_stop_speaking()
	_pending_alarm = origin
	if seat_phase == SeatPhase.AT_DESK:
		_stand_up()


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
