class_name AuirelAmbientActor
extends CharacterBody3D
## Offline ambient role: physical locomotion, authored work stops and interrupts.

var profile: Node3D
var navigation: AuirelCrowdNavigation
var director: Node3D
var persona: Node3D
var role: StringName
var mode: StringName = &"routine"
var current_action: StringName = &""
var destination := Vector3.ZERO
var partner: AuirelAmbientActor
var greeted_count: int = 0
var flee_count: int = 0
var _stops: Array[Node] = []
var _stop_index: int = 0
var _path := PackedVector3Array()
var _path_index: int = 0
var _moving: bool = false
var _remaining: float = 0.0
var _blocked: float = 0.0
var _retries: int = 0
var _focus: Node3D
var _face := Vector3.FORWARD
var _pending_clip: StringName = &"Idle"
var _pending_seconds: float = 5.0
var _travel_clip: StringName = &"Walk"
var _pending_line: String = ""
var _speech: Label3D
var _speech_time: float = 0.0
var _clips: Dictionary = {}
var _talk_clips := PackedStringArray()
var _talk_clock: float = 0.0
var _talk_index: int = 0
var _event_cooldown: float = 0.0
var _flee_safe_time: float = 0.0
var _threat_origin := Vector3.ZERO
var _fear_stage: int = 0
var _standing_body: StaticBody3D
var _was_knocked_out: bool = false
var _was_flash_blind: bool = false
var _seat: Node
var _pending_seated: bool = false
var _speech_mouth: Node
var _incident_index: int = 0


func _ready() -> void:
	role = profile.role
	collision_layer = 1
	collision_mask = 13
	floor_snap_length = 0.32
	persona = (profile.character as PackedScene).instantiate() as Node3D
	persona.name = "Persona"
	persona.patrol_enabled = false
	add_child(persona)
	_speech_mouth = preload("res://scripts/presentation/npc_speech_mouth.gd").new()
	_speech_mouth.name = "SpeechMouth"
	persona.add_child(_speech_mouth)
	_speech_mouth.setup(persona, 0.008 if role == &"boss" else 0.012)
	_standing_body = persona.get_node("CollisionBody") as StaticBody3D
	_standing_body.collision_layer = 0
	_standing_body.collision_mask = 0
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = profile.body_radius
	capsule.height = profile.body_height
	collider.shape = capsule
	collider.position.y = capsule.height / 2
	add_child(collider)
	persona.died.connect(_on_death)
	_stops = profile.get_children()
	_speech = Label3D.new()
	_speech.position.y = profile.body_height + 0.22
	_speech.pixel_size = 0.0025
	_speech.font_size = 22
	_speech.outline_size = 5
	_speech.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_speech.no_depth_test = false
	_speech.hide()
	persona.add_child(_speech)
	if role == &"boss":
		var cigar := preload("res://scripts/presentation/npc_mouth_cigar.gd").new()
		cigar.name = "MouthCigar"
		persona.add_child(cigar)
	var seat: PhysicsBody3D = director.boss_chair if role == &"boss" else null
	if not profile.authored_seat_path.is_empty():
		seat = profile.get_node(profile.authored_seat_path) as PhysicsBody3D
	if seat != null:
		_seat = preload("res://scripts/presentation/npc_seated_pose.gd").new()
		_seat.name = "SeatedPose"
		add_child(_seat)
		_seat.setup(self, persona, seat, collider, profile.seated_root_offset)
	_start_stop(0)


func _start_stop(index: int) -> void:
	mode = &"routine"
	partner = null
	_focus = null
	_stop_index = index % _stops.size()
	var stop := _stops[_stop_index] as Marker3D
	_pending_clip = stop.action
	_pending_seconds = stop.seconds * randf_range(0.9, 1.1)
	_pending_line = stop.line
	_pending_seated = stop.seated
	_travel_clip = stop.travel_action
	_face = stop.global_basis.z
	_go_to(stop.global_position)


func _go_to(point: Vector3) -> void:
	destination = navigation.nearest(point, uses_public_routes())
	_path = route_to(destination)
	_path_index = 0
	_blocked = 0.0
	_retries = 0
	_moving = true
	if not destination.is_finite() or _path.is_empty():
		_moving = false
		_remaining = 1.0
		_play(&"Idle")
		return
	if global_position.distance_to(destination) < 0.25:
		_arrive()
	else:
		if _seat != null:
			_seat.set_seated(false)
		_play(_travel_clip)


func route_to(point: Vector3, occupied := PackedVector3Array()) -> PackedVector3Array:
	var route := navigation.path(global_position, point, uses_public_routes(), occupied)
	if not profile.route_bounds.has_area():
		return route
	for step: Vector3 in route:
		if not can_route_through(step):
			return PackedVector3Array()
	return route


func can_route_through(point: Vector3) -> bool:
	var bounds: Rect2 = profile.route_bounds
	return not bounds.has_area() or bounds.has_point(Vector2(point.x, point.z))


func _arrive() -> void:
	_moving = false
	velocity.x = 0
	velocity.z = 0
	if mode == &"meet":
		mode = &"wait_social"
		_remaining = 18.0
		_play(&"Idle")
		return
	if _seat != null:
		_seat.set_seated(mode == &"routine" and _pending_seated)
	if mode == &"flee" and role == &"dealer" and not navigation.is_public(global_position):
		mode = &"hide"
		_pending_seconds = randf_range(20.0, 30.0)
		_pending_clip = &"Lookout"
	_play(_pending_clip)
	_remaining = _pending_seconds
	var animation := persona._animation_player.get_animation(persona._animation_player.current_animation) as Animation
	if animation != null and animation.loop_mode == Animation.LOOP_NONE:
		_remaining = maxf(_remaining, animation.length)
	if not _pending_line.is_empty():
		say(_pending_line)


func _play(clip: StringName) -> void:
	if not _clips.has(clip):
		var resolved: StringName = persona._resolve_animation(clip)
		if resolved.is_empty():
			resolved = persona._resolve_animation(&"Idle")
		_clips[clip] = persona._prepare_animation(resolved)
	var resolved_clip: StringName = _clips[clip]
	if _seat != null and not profile.authored_seated_actions.has(clip):
		resolved_clip = _seat.resolve(resolved_clip)
	if clip == current_action and persona._animation_player.current_animation == resolved_clip and persona._animation_player.is_playing():
		return
	current_action = clip
	persona._animation_player.play(resolved_clip, 0.2)


func _physics_process(delta: float) -> void:
	if mode == &"dead":
		return
	if persona.is_flash_blind() and not persona.is_knocked_out():
		_stop_speaking()
		if not _was_flash_blind:
			_was_flash_blind = true
			persona._animation_player.pause()
		velocity = Vector3.ZERO
		return
	if _was_flash_blind:
		_was_flash_blind = false
		if not persona.is_knocked_out():
			_play(current_action)
	if persona.is_knocked_out():
		_stop_speaking()
		_was_knocked_out = true
		collision_layer = 0
		collision_mask = 0
		velocity = Vector3.ZERO
		return
	if _was_knocked_out:
		_was_knocked_out = false
		collision_layer = 1
		collision_mask = 13
		# Shared recovery restores the prefab's static body. This actor owns
		# the live capsule, so leave only that capsule active after recovery.
		_standing_body.set_deferred("collision_layer", 0)
		_standing_body.set_deferred("collision_mask", 0)
		_play(_travel_clip if _moving else current_action)
	_event_cooldown = maxf(0, _event_cooldown - delta)
	_speech_time = maxf(0, _speech_time - delta)
	_speech.visible = _speech_time > 0.0
	if not is_on_floor():
		velocity += get_gravity() * delta
	if _moving:
		_walk(delta)
	else:
		velocity.x = move_toward(velocity.x, 0, delta * 5)
		velocity.z = move_toward(velocity.z, 0, delta * 5)
		if _seat != null and _seat.seated:
			velocity = Vector3.ZERO
		else:
			move_and_slide()
		var face := _face
		if is_instance_valid(_focus):
			face = _focus.global_position - global_position
		if Vector2(face.x, face.z).length_squared() > 0.01:
			rotation.y = lerp_angle(rotation.y, atan2(face.x, face.z), minf(delta * 4.0, 1.0))
		_remaining -= delta
		if mode == &"talk":
			_talk_clock += delta
			if _talk_clock > 3.6 and not _talk_clips.is_empty():
				_talk_clock = 0
				_talk_index = (_talk_index + 1) % _talk_clips.size()
				_play(StringName(_talk_clips[_talk_index]))
		if _remaining <= 0:
			if mode == &"routine":
				_start_stop(_stop_index + 1)
			elif mode == &"talk" and role == &"boss":
				_start_stop(_stop_index + 1) # One brief visit, then back to his chair.
			elif mode in [&"flee", &"hide"]:
				var threat_near: bool = director.police_near(self, 6.0) if role == &"dealer" else global_position.distance_to(_threat_origin) < 6.0
				var threat_around: bool = director.police_near(self, 10.0) if role == &"dealer" else global_position.distance_to(_threat_origin) < 8.0
				if threat_near and _remaining < -2.0:
					flee_from(director.actors[&"officer"].global_position if role == &"dealer" else _threat_origin)
				elif not threat_around:
					_flee_safe_time += delta
					if _flee_safe_time >= 3.0:
						_start_stop(0 if role == &"dealer" else _stop_index)
				else:
					_flee_safe_time = 0
			elif mode == &"fear":
				if not profile.incident_actions.is_empty() and _fear_stage == 0 and global_position.distance_to(_threat_origin) < 9.0:
					_fear_stage = 1
					_remaining = 2.0
					_play(&"HandsUp" if global_position.distance_to(_threat_origin) < 4.0 else &"Cower")
				elif role == &"citizen2" and _fear_stage == 0 and global_position.distance_to(director.player.global_position) < 6.0:
					_fear_stage = 1
					_remaining = 3.0
					_play(&"HandsUp" if global_position.distance_to(director.player.global_position) < 3.0 else &"Cower")
				else:
					flee_from(_threat_origin)
			else:
				_start_stop(_stop_index)
	if role == &"dealer" and mode not in [&"flee", &"hide"] and director.police_near(self, 6.0):
		flee_from(director.actors[&"officer"].global_position)
	elif role == &"dealer" and mode == &"routine" and _event_cooldown <= 0 and global_position.distance_to(director.player.global_position) < 3.0 and can_see_through_smoke(director.player):
		mode = &"offer"
		_moving = false
		_focus = director.player
		_remaining = 4.0
		_event_cooldown = 15.0
		_play(&"Psst")
		say("Psst. Looking for something?")


func _walk(delta: float) -> void:
	if _seat != null and _seat.amount > 0.01:
		velocity = Vector3.ZERO
		return # Finish standing up beside the chair before walking away.
	while _path_index < _path.size() and Vector2(_path[_path_index].x - global_position.x, _path[_path_index].z - global_position.z).length() < 0.22:
		_path_index += 1
	if _path_index >= _path.size():
		_arrive()
		return
	var lookahead := mini(_path_index + 5, _path.size() - 1)
	while lookahead > _path_index and not navigation.segment_clear(global_position, _path[lookahead], uses_public_routes()):
		lookahead -= 1
	# Swept shortcuts consume their skipped points; otherwise the actor can
	# oscillate at the lookahead while waiting to reach a point behind it.
	_path_index = lookahead
	var direction := _path[lookahead] - global_position
	direction.y = 0
	direction = direction.normalized()
	var separation := Vector3.ZERO
	for other: AuirelAmbientActor in director.actors.values():
		if other == self or other.mode == &"dead":
			continue
		var away := global_position - other.persona.global_position
		away.y = 0
		if away.length() < 1.0 and away.length() > 0.01:
			separation += away.normalized() * (1.0 - away.length())
			if direction.dot(away.normalized()) < -0.6:
				separation += Vector3(direction.z, 0, -direction.x) * (1.0 - away.length()) * 2.0
	var player_away := global_position - (director.player as Node3D).global_position
	player_away.y = 0
	if player_away.length() < 1.15 and player_away.length() > 0.01:
		var weight := 1.15 - player_away.length()
		separation += player_away.normalized() * weight
		if direction.dot(player_away.normalized()) < -0.5:
			separation += Vector3(direction.z, 0, -direction.x) * weight * 2.5
	direction = (direction + separation * 1.4).normalized()
	var next := global_position + direction * 0.5
	if not can_route_through(next) or (uses_public_routes() and not navigation.is_public(next)):
		direction = (_path[_path_index] - global_position).normalized()
	var speed := _travel_speed()
	speed *= clampf(global_position.distance_to(destination) * 2.0, 0.25, 1.0)
	velocity.x = move_toward(velocity.x, direction.x * speed, delta * 4)
	velocity.z = move_toward(velocity.z, direction.z * speed, delta * 4)
	rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), minf(delta * 6, 1.0))
	var before := global_position
	move_and_slide()
	var travelled := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	_blocked = _blocked + delta if travelled < 0.002 else maxf(0, _blocked - delta * 0.5)
	if _blocked > 1.5:
		_blocked = 0
		_retries += 1
		navigation.refresh_near(global_position + direction)
		var occupied := PackedVector3Array()
		for other: AuirelAmbientActor in director.actors.values():
			if other != self and other.mode != &"dead" and global_position.distance_to(other.persona.global_position) < 3.0:
				occupied.append(other.persona.global_position)
		_path = route_to(destination, occupied)
		_path_index = 0
		if _retries > 3 or _path.is_empty():
			# Never teleport through a moved cabinet or a blocking player.
			if mode == &"flee":
				flee_from(_threat_origin)
			elif mode == &"meet" or mode == &"wait_social":
				cancel_social()
			else:
				_start_stop(_stop_index + 1)


func _travel_speed() -> float:
	var default_speed: float = profile.walk_speed * (2.4 if mode == &"flee" else 1.0)
	return profile.travel_speeds.get(_travel_clip, default_speed)


func can_see_through_smoke(target: Node3D) -> bool:
	var eye := persona.global_position + Vector3.UP * 1.3
	var target_eye := target.global_position + Vector3.UP * 1.3
	return not persona.is_flash_blind() and not GrenadeBurst.blocks_sight(self, eye, target_eye)


func greet_player(player: CharacterBody3D) -> bool:
	if persona.is_knocked_out() or _event_cooldown > 0 or mode in [&"dead", &"flee", &"meet", &"talk", &"wait_social"] or not can_see_through_smoke(player):
		return false
	greeted_count += 1
	_event_cooldown = 20.0
	_focus = player
	mode = &"greet"
	_pending_seconds = 4.0
	_pending_line = "Welcome to Auirel. Let me show you the collection."
	_pending_clip = &"Greet" if role == &"salesman" else &"Welcome"
	_travel_clip = &"Walk"
	if role == &"salesman":
		_go_to(Vector3(-2.6, 0.16, -9.6))
	else:
		_arrive()
	return true


func begin_social(other: AuirelAmbientActor, point: Vector3) -> bool:
	if persona.is_knocked_out() or mode in [&"dead", &"flee", &"greet", &"meet", &"talk", &"wait_social"]:
		return false
	partner = other
	_focus = other
	mode = &"meet"
	_travel_clip = &"Walk"
	_go_to(point)
	return true


func talk(clips: PackedStringArray, line: String) -> void:
	mode = &"talk"
	_moving = false
	_remaining = 9.0
	_talk_clock = 0
	_talk_index = 0
	_talk_clips = clips
	_play(StringName(clips[0]))
	say(line, 5.0)


func cancel_social() -> void:
	partner = null
	_start_stop(_stop_index)


func flee_from(threat: Vector3) -> void:
	if mode == &"dead":
		return
	_stop_speaking()
	mode = &"flee"
	flee_count += 1
	_flee_safe_time = 0
	_threat_origin = threat
	_focus = null
	partner = null
	_pending_clip = &"Cower" if not profile.incident_actions.is_empty() else &"Idle"
	_pending_seconds = 0.0
	_pending_line = ""
	_travel_clip = &"Run" if role == &"dealer" else &"Flee"
	var escape: Vector3 = director.escape_point(self, threat)
	_go_to(escape)


func react_to_shot(origin: Vector3, noise_scale: float = 1.0) -> void:
	if mode == &"dead" or persona.is_knocked_out() or global_position.distance_to(origin) > 18.0 * noise_scale:
		return
	_stop_speaking()
	if profile.pedestrian:
		if mode in [&"fear", &"flee"]:
			return
		if _seat != null:
			_seat.set_seated(false)
		_threat_origin = origin
		_fear_stage = 0
		mode = &"fear"
		_moving = false
		_focus = director.player
		_remaining = 3.2
		if not persona._resolve_animation(&"Shocked").is_empty():
			_play(&"Shocked")
		else:
			_play(&"HandsUp" if global_position.distance_to(origin) < 4.0 else &"Cower")
		return
	if role == &"dealer":
		flee_from(origin)
		return
	mode = &"alarm"
	_focus = director.player
	_moving = false
	_remaining = 5.0
	_play(&"RadioTalk" if role == &"security" else (&"StopGesture" if role in [&"bouncer", &"bouncer2"] else &"Idle"))
	if role == &"security":
		say("Security, shots outside. Stay back.")


func report_gunfire_on_radio(origin: Vector3) -> void:
	if role == &"detective" and mode == &"combat":
		return
	if not persona._resolve_animation(&"RadioTalk").is_empty():
		mode = &"alarm"
		_remaining = 4.0
		_moving = false
		_focus = null
		_face = origin - global_position
		_play(&"RadioTalk")
	var indoors := Rect2(-16.5, -28.7, 32.5, 21.7).has_point(Vector2(origin.x, origin.z))
	say("Dispatch, shots reported %s the jewelry store. Send a unit." % ("inside" if indoors else "outside"))


func notice_incident(origin: Vector3) -> void:
	if profile.incident_actions.is_empty() or mode != &"routine" or persona.is_knocked_out() or persona.is_flash_blind():
		return
	var offset := origin - global_position
	if offset.length() > 16.0:
		return
	if _seat != null and _seat.seated:
		return
	mode = &"incident"
	_moving = false
	_face = offset
	_remaining = 7.0
	_play(profile.incident_actions[_incident_index])
	_incident_index = (_incident_index + 1) % profile.incident_actions.size()


func interact(actor: CharacterBody3D) -> bool:
	if role == &"dealer":
		if not actor.open_dealer_shop(self):
			return false
		_focus = actor
		mode = &"offer"
		_moving = false
		_remaining = 12.0
		return true
	if not multiplayer.is_server() or mode in [&"dead", &"flee", &"hide"] or persona.is_knocked_out() or _event_cooldown > 0 or not can_see_through_smoke(actor):
		return false
	if _seat != null and _seat.seated and role != &"boss":
		return false
	_event_cooldown = 8
	_focus = actor
	mode = &"greet"
	_moving = false
	_remaining = 4
	match role:
		&"salesman":
			_play(&"ShowRing")
			say("Take a look at this one.")
		&"assistant":
			_play(&"Welcome")
			say("Hello! Let me know if I can help.")
		&"boss":
			_play(&"FingerWag")
			say("My staff will look after you.")
		&"bouncer", &"bouncer2":
			_play(&"Idle")
			say("Welcome. Take your time inside.")
		&"security":
			_play(&"IdleRadio")
			say("Everything in order?")
		&"officer":
			_play(&"Idle")
			say("Good afternoon.")
		_:
			_play(profile.greeting)
	return true


func shop_name() -> String:
	return "Street Dealer"


func shop_offers() -> Array[Dictionary]:
	return [{"id": 3, "name": "Joint", "price": 20}, {"id": 4, "name": "Cigar", "price": 35}]


func can_shop(actor: CharacterBody3D) -> bool:
	return multiplayer.is_server() and role == &"dealer" and not actor._is_dead \
		and mode not in [&"dead", &"flee", &"hide"] and not persona.is_knocked_out() \
		and actor._is_valid_interaction_target(self) and can_see_through_smoke(actor)


func buy_shop_item(actor: CharacterBody3D, item: int) -> String:
	if not can_shop(actor) or item not in [3, 4]:
		return "Dealer unavailable"
	var offer := shop_offers()[item - 3]
	if not actor.buy_smoke(item, int(offer.price)):
		return "Need $%d in pocket cash" % offer.price
	_event_cooldown = 8
	_focus = actor
	mode = &"offer"
	_moving = false
	_remaining = 4
	_play(&"HandOff")
	say("Here you go.", 4)
	return "%s added to Q" % offer.name


func get_prompt() -> String:
	if mode in [&"dead", &"flee", &"hide"] or persona.is_knocked_out():
		return ""
	if _seat != null and _seat.seated and role != &"boss":
		return ""
	if role == &"dealer":
		return "E — Browse Street Dealer"
	return "E — Talk to " + String(profile.display_name)


func uses_public_routes() -> bool:
	return profile.pedestrian or profile.role == &"officer"


func say(line: String, seconds: float = 3.5) -> void:
	if mode == &"dead" or persona.is_knocked_out() or line.strip_edges().is_empty() or seconds <= 0:
		_stop_speaking()
		return
	_speech.text = line
	_speech_time = seconds
	_speech.show()
	_speech_mouth.say(line, seconds)


func _stop_speaking() -> void:
	_speech_time = 0
	_speech.hide()
	_speech_mouth.stop()


func apply_weapon_damage(damage: float, part: String) -> void:
	persona.apply_weapon_damage(damage, part)


func apply_vehicle_impact(damage: float, launch: Vector3, source: StreetCar = null) -> void:
	persona.apply_vehicle_impact(damage, launch, source)


func _on_death() -> void:
	mode = &"dead"
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	_stop_speaking()
	_moving = false
