extends SceneTree
## Godot --headless --fixed-fps 60 --path . --script res://tests/auirel_street_citizens_smoke.gd

const ROLES: Array[StringName] = [&"elderly_man", &"jogger", &"office_worker", &"courier"]
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(1176)
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	var population := current_scene.get_node("Population") as Node3D
	var player := current_scene.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	player.global_position = Vector3(-1.0, 0.16, -5.8)
	await population.population_ready
	var seen: Dictionary = {}
	for role: StringName in ROLES:
		var actor := population.actors[role] as AuirelAmbientActor
		seen[role] = {}
		var from := actor.global_position
		var reachable := actor.navigation.is_public(from)
		for stop: Marker3D in actor.profile.get_children():
			var route := actor.navigation.path(from, stop.global_position, true)
			reachable = reachable and not route.is_empty() and route[-1].distance_to(stop.global_position) < 0.45
			if not route.is_empty():
				from = route[-1]
		_check(reachable, "%s has reachable stops on public streets" % role)

	var kept_clear := true
	var fed_birds := false
	for frame: int in 9600:
		await physics_frame
		for role: StringName in ROLES:
			var actor := population.actors[role] as AuirelAmbientActor
			if actor.persona._animation_player.is_playing():
				seen[role][actor.current_action] = true
			if kept_clear and (not actor.navigation.is_public(actor.global_position) or actor.global_position.y < -0.01):
				kept_clear = false
				print(role, " left the public surface at ", actor.global_position, " during ", actor.current_action)
		fed_birds = fed_birds or is_instance_valid(population._pigeons)
	_check(kept_clear, "All four stay above the ground and on public routes")
	_check(fed_birds, "The elderly man's feeding animation draws a flock")

	for role: StringName in ROLES:
		var actor := population.actors[role] as AuirelAmbientActor
		actor._moving = false
		if actor._seat != null:
			actor._seat.set_seated(false)
		for clip: StringName in actor.profile.incident_actions:
			actor.mode = &"routine"
			actor.notice_incident(actor.global_position + Vector3.FORWARD * 4.0)
			_check(actor.mode == &"incident" and actor.current_action == clip, "%s reacts with %s" % [role, clip])
			seen[role][actor.current_action] = true
		for distance: float in [2.5, 6.0]:
			actor.mode = &"routine"
			actor.react_to_shot(actor.global_position + Vector3.RIGHT * distance)
			_check(actor.mode == &"fear" and actor.current_action == &"Shocked", "%s plays the initial alarm reaction" % role)
			seen[role][actor.current_action] = true
			actor._remaining = 0.0
			await physics_frame
			await physics_frame
			var expected := &"HandsUp" if distance < 4.0 else &"Cower"
			_check(actor.current_action == expected, "%s uses %s at %.1f m" % [role, expected, distance])
			seen[role][actor.current_action] = true
		actor._remaining = 0.0
		await physics_frame
		await physics_frame
		_check(actor.mode == &"flee" and actor.current_action == &"Flee", "%s flees on the public grid" % role)
		seen[role][actor.current_action] = true
		var unused: PackedStringArray = []
		for clip: StringName in actor.persona.preview_clips:
			if not seen[role].has(clip):
				unused.append(String(clip))
		_check(unused.is_empty(), "%s uses every imported clip (%s)" % [role, unused])

	var jogger := population.actors[&"jogger"] as AuirelAmbientActor
	var window := current_scene.get_node("StorefrontWindows/WestSidelight") as StaticBody3D
	jogger.mode = &"routine"
	jogger._moving = false
	jogger.global_position = population.navigation.nearest(window.global_position + Vector3(0, -2.1, 2.0), true)
	await physics_frame
	_check(window.interact(player) and jogger.mode == &"incident", "Breaking a nearby storefront pane triggers a witness reaction")
	print("Auirel street citizens smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
