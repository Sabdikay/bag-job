extends Node3D
## Offline district population director: work, patrol, greeting and social events.

signal population_ready
signal gunfire_reported(origin: Vector3, suspect: CharacterBody3D)
const ACTOR_SCRIPT := preload("res://scripts/ai/auirel_ambient_actor.gd")
const DETECTIVE_SCRIPT := preload("res://scripts/ai/auirel_detective.gd")
const PIGEON_FLOCK := preload("res://scripts/presentation/street_pigeon_flock.gd")
var navigation: AuirelCrowdNavigation
var actors: Dictionary = {}
var player: CharacterBody3D
var ready_to_live: bool = false
var conversation_count: int = 0
var customer_count: int = 0
var boss_chair: PhysicsBody3D
var _was_inside: bool = false
var _social_clock: float = 22.0
var _pair: Array[AuirelAmbientActor] = []
var _pair_clock: float = 0.0
var _weapon: PistolWeapon
var _pair_boss_next: bool = false
var _boss_was_in_store: bool = false
var _customer_clock: float = 12.0
var _customer_pair: Array[AuirelAmbientActor] = []
var _customer_wait: float = 0.0
var _pigeons: Node3D


func _ready() -> void:
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return # Auirel is an offline walkthrough; do not invent client-owned NPCs.
	player = get_parent().get_node("TestPlayer") as CharacterBody3D
	boss_chair = get_parent().get_node("Furniture/ManagerOffice/DeskChair") as PhysicsBody3D
	navigation = AuirelCrowdNavigation.new()
	navigation.name = "CrowdNavigation"
	add_child(navigation)
	_start()


func _start() -> void:
	await get_tree().physics_frame
	await navigation.build(player)
	for profile: Node3D in $Schedules.get_children():
		var actor := _make_actor(profile)
		actor.name = profile.name
		actor.profile = profile
		actor.navigation = navigation
		actor.director = self
		var public_only: bool = actor.uses_public_routes()
		var spawn := navigation.nearest((profile.get_child(0) as Node3D).global_position, public_only)
		assert(spawn.is_finite() and actor.can_route_through(spawn), "Ambient role needs a clear authored spawn")
		actor.position = to_local(spawn)
		actor.rotation.y = (profile.get_child(0) as Node3D).rotation.y
		actors[profile.role] = actor
		add_child(actor)
		navigation.ignored.append(actor.get_rid())
	for node: Node in get_tree().get_nodes_in_group(&"blast_glass"):
		if node is AuirelBreakableWindow and get_parent().is_ancestor_of(node):
			node.disturbed.connect(_on_commotion)
	add_to_group(&"ambient_incident_listeners")
	ready_to_live = true
	population_ready.emit()


func _make_actor(profile: Node3D) -> AuirelAmbientActor:
	if profile is AccountantProfile:
		return AuirelAccountant.new()
	if profile.role == &"detective":
		return DETECTIVE_SCRIPT.new() as AuirelAmbientActor
	if profile.role in [&"officer", &"security", &"bouncer", &"bouncer2"]:
		return AuirelResponder.new()
	return ACTOR_SCRIPT.new() as AuirelAmbientActor


func _physics_process(delta: float) -> void:
	if not ready_to_live:
		return
	var player_location := player.global_position
	var inside := Rect2(-15.8, -19.4, 23.8, 12.05).has_point(Vector2(player_location.x, player_location.z))
	if inside and not _was_inside:
		actors[&"salesman"].greet_player(player)
	_was_inside = inside
	_update_customers(delta)
	_update_pigeons()
	# Hook real shots, not frame-based guesses from recoil or ammo.
	var current: PistolWeapon = player._pistol
	if current != _weapon:
		if is_instance_valid(_weapon) and _weapon.shot_fired.is_connected(_on_shot):
			_weapon.shot_fired.disconnect(_on_shot)
		_weapon = current
		if is_instance_valid(_weapon):
			_weapon.shot_fired.connect(_on_shot)
	_social_clock -= delta
	var boss_inside: bool = actors[&"boss"].global_position.z > -12.8
	if boss_inside and not _boss_was_in_store:
		_pair_boss_next = true
		_social_clock = minf(_social_clock, 4.0)
		if not _pair.is_empty():
			for actor: AuirelAmbientActor in _pair:
				if actor.mode in [&"meet", &"wait_social"]:
					actor.cancel_social()
			_pair.clear()
	_boss_was_in_store = boss_inside
	if _pair.is_empty() and _social_clock <= 0:
		_social_clock = randf_range(32.0, 48.0) if start_staff_conversation() else 4.0
	if not _pair.is_empty():
		_pair_clock += delta
		if _pair[0].mode == &"wait_social" and _pair[1].mode == &"wait_social":
			conversation_count += 1
			var first := _pair[0]
			var second := _pair[1]
			if first.role == &"boss":
				first.talk(PackedStringArray(["Beckon", "AdjustTie"]), "Everything in order today?")
				second.talk(PackedStringArray(["Greet", "PointShowcase"]), "Of course. The collection is ready.")
			else:
				first.talk(PackedStringArray(["Greet", "ShowRing"]), "The new pieces look good, don't they?")
				second.talk(PackedStringArray(["Welcome", "Giggle", "ClapDelighted"]), "Yes! I'll get the counter ready.")
			_pair.clear()
		elif _pair_clock > 28.0 or _pair[0].mode == &"dead" or _pair[1].mode == &"dead" or not _pair[0].mode in [&"meet", &"wait_social"] or not _pair[1].mode in [&"meet", &"wait_social"]:
			for actor: AuirelAmbientActor in _pair:
				if actor.mode in [&"meet", &"wait_social"]:
					actor.cancel_social()
			_pair.clear()


func start_staff_conversation() -> bool:
	if not _pair.is_empty():
		return false
	var first := actors[&"salesman"] as AuirelAmbientActor
	var second := actors[&"assistant"] as AuirelAmbientActor
	var boss := actors[&"boss"] as AuirelAmbientActor
	if _pair_boss_next and boss.global_position.z > -12.8:
		first = boss
		second = actors[&"salesman"]
	if first.mode != &"routine" or second.mode != &"routine":
		return false
	var a := $SocialA.global_position as Vector3
	var b := $SocialB.global_position as Vector3
	if first.role == &"boss":
		a = $BossSocialA.global_position
		b = $BossSocialB.global_position
	if not first.begin_social(second, a):
		return false
	if not second.begin_social(first, b):
		first.cancel_social()
		return false
	_pair = [first, second]
	_pair_clock = 0.0
	_pair_boss_next = first.role != &"boss"
	return true


func police_near(actor: AuirelAmbientActor, distance: float) -> bool:
	var officer := actors.get(&"officer") as AuirelAmbientActor
	if officer == null or officer.mode == &"dead" or actor.global_position.distance_to(officer.global_position) > distance:
		return false
	if not actor.can_see_through_smoke(officer):
		return false
	var eye := actor.global_position + Vector3.UP * 1.3
	var target := officer.global_position + Vector3.UP * 1.3
	var ray := PhysicsRayQueryParameters3D.create(eye, target, 1, navigation.ignored)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func escape_point(actor: AuirelAmbientActor, threat: Vector3) -> Vector3:
	var from := actor.global_position
	var alley_hideout := actor.role == &"dealer"
	var best := from
	var distance := -INF
	var stops := $DealerHideouts if alley_hideout else $Escapes
	for stop: Node3D in stops.get_children():
		var point := navigation.nearest(stop.global_position, actor.uses_public_routes())
		if not point.is_finite() or not actor.can_route_through(point):
			continue
		var route := actor.route_to(point)
		if route.is_empty():
			continue
		var clearance := from.distance_to(threat)
		for step: Vector3 in route:
			clearance = minf(clearance, step.distance_to(threat))
		# Prefer escape paths that do not run straight past the threat.
		var score := clearance * 35.0 + point.distance_to(threat) - from.distance_to(point) * 0.3
		if alley_hideout:
			var sight := PhysicsRayQueryParameters3D.create(threat + Vector3.UP * 1.3, point + Vector3.UP * 1.3, 1, navigation.ignored)
			if not get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
				score += 30.0 # Get behind buildings, rather than only running farther.
		if score > distance:
			distance = score
			best = point
	return best


func _update_customers(delta: float) -> void:
	_customer_clock -= delta
	if not _customer_pair.is_empty():
		_customer_wait += delta
		var meeting_dealer := _customer_pair[0]
		var citizen := _customer_pair[1]
		if meeting_dealer.mode == &"wait_social" and citizen.mode == &"wait_social" and meeting_dealer.can_see_through_smoke(citizen) and citizen.can_see_through_smoke(meeting_dealer):
			customer_count += 1
			var interested := customer_count % 2 == 0
			meeting_dealer.talk(PackedStringArray(["Psst", "HandOff" if interested else "Idle"]), "Looking for something?")
			citizen.talk(PackedStringArray(["Wave", "Idle"]), "Let me see." if interested else "Not today, thanks.")
			_customer_pair.clear()
			_customer_clock = 50.0
		elif _customer_wait > 24.0 or meeting_dealer.mode not in [&"meet", &"wait_social"] or citizen.mode not in [&"meet", &"wait_social"]:
			for actor: AuirelAmbientActor in _customer_pair:
				if actor.mode in [&"meet", &"wait_social"]:
					actor.cancel_social()
			_customer_pair.clear()
			_customer_clock = 18.0
		return
	if _customer_clock > 0:
		return
	_customer_clock = 2.0
	var dealer := actors[&"dealer"] as AuirelAmbientActor
	if dealer.mode != &"routine" or not navigation.is_public(dealer.global_position) or police_near(dealer, 10.0):
		return
	var customer: AuirelAmbientActor
	var closest := 12.0
	for role: StringName in [&"citizen", &"citizen2"]:
		var candidate := actors[role] as AuirelAmbientActor
		var distance := dealer.global_position.distance_to(candidate.global_position)
		if candidate.mode == &"routine" and not candidate.persona.is_knocked_out() and distance < closest:
			customer = candidate
			closest = distance
	if customer != null:
		start_customer_conversation(customer)


func start_customer_conversation(customer: AuirelAmbientActor) -> bool:
	var dealer := actors[&"dealer"] as AuirelAmbientActor
	if not _customer_pair.is_empty() or dealer.mode != &"routine" or dealer.persona.is_knocked_out() or customer.mode != &"routine" or police_near(dealer, 10.0):
		return false
	if not navigation.is_public(customer.global_position) or customer.persona.is_knocked_out() or not dealer.can_see_through_smoke(customer) or not customer.can_see_through_smoke(dealer):
		return false
	var toward := dealer.global_position - customer.global_position
	toward.y = 0
	if toward.length() < 0.1:
		toward = Vector3.RIGHT
	var meeting := navigation.nearest(customer.global_position + toward.normalized() * 1.6, true)
	if not meeting.is_finite() or navigation.path(dealer.global_position, meeting).is_empty():
		return false
	if meeting.distance_to(customer.global_position) < 1.1:
		return false
	dealer.begin_social(customer, meeting)
	customer.begin_social(dealer, customer.global_position)
	_customer_pair = [dealer, customer]
	_customer_wait = 0
	return true


func _on_shot(origin: Vector3) -> void:
	report_shot(origin, player, _weapon.get_shot_noise_scale())


func report_shot(origin: Vector3, source: Node3D, noise_scale: float = 1.0) -> void:
	if is_instance_valid(_pigeons) and _pigeons.global_position.distance_to(origin) < 18.0:
		_pigeons.scatter(origin)
		_pigeons = null
	for actor: AuirelAmbientActor in actors.values():
		if actor == source:
			continue
		if actor is AuirelDetective:
			actor.notice_report(origin, source)
		else:
			actor.react_to_shot(origin, noise_scale)
	if source == player:
		gunfire_reported.emit(origin, player)


func react_to_explosion(origin: Vector3) -> void:
	report_shot(origin, null)


func _on_commotion(origin: Vector3) -> void:
	for actor: AuirelAmbientActor in actors.values():
		if actor.profile.incident_actions.is_empty() or actor.global_position.distance_to(origin) > 16.0:
			continue
		var eye := actor.global_position + Vector3.UP * 1.3
		var line := PhysicsRayQueryParameters3D.create(eye, origin, 1, navigation.ignored)
		if get_world_3d().direct_space_state.intersect_ray(line).is_empty() and not GrenadeBurst.blocks_sight(actor, eye, origin):
			actor.notice_incident(origin)


func _update_pigeons() -> void:
	var elder := actors[&"elderly_man"] as AuirelAmbientActor
	var feeding: bool = elder.mode == &"routine" and elder.current_action == &"FeedPigeons" \
		and not elder.persona.is_knocked_out() and not elder.persona.is_flash_blind()
	if feeding and not is_instance_valid(_pigeons):
		_pigeons = PIGEON_FLOCK.new()
		_pigeons.name = "StreetPigeons"
		add_child(_pigeons)
		_pigeons.global_position = elder.persona.global_position + elder.persona.global_basis.z * 1.12
		_pigeons.spawn(4)
	elif not feeding and is_instance_valid(_pigeons):
		_pigeons.leave()
		_pigeons = null
