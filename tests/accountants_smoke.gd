extends SceneTree
## Godot --headless --fixed-fps 60 --path . --script res://tests/accountants_smoke.gd

const NAMES: Array[String] = ["Harold", "Nina", "Victor"]
const CLIPS: Array[StringName] = [
	&"Idle", &"Walk", &"Run", &"Talk", &"CountCash", &"Calculator", &"LedgerWrite", &"CheckBill",
	&"HandOverMoney", &"HandsUp", &"Cower", &"Flee", &"Shocked", &"Watch", &"FilmIncident", &"CallPolice",
	&"SitDown", &"StandUp", &"SitIdle", &"Type", &"Stamp",
]

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(4473)
	await _check_previews()
	change_scene_to_file("res://scenes/levels/auirel.tscn")
	await scene_changed
	await _check_office()
	print("Accountants smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_previews() -> void:
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await _frames(4)
	var player := current_scene.get_node("TestPlayer") as CharacterBody3D
	for cast_name: String in NAMES:
		var model := current_scene.get_node(cast_name) as Node3D
		var interaction := model.get_node("CollisionBody")
		var animator: AnimationPlayer = model._animation_player
		var seen := PackedStringArray([String(animator.current_animation)])
		for index: int in range(1, CLIPS.size()):
			interaction.interact(player)
			animator.advance(0.0)
			seen.append(animator.current_animation)
		_check(seen.size() == CLIPS.size() and Array(seen).all(func(clip: String) -> bool: return CLIPS.has(StringName(clip)))
			and CLIPS.all(func(clip: StringName) -> bool: return seen.has(String(clip))),
			"%s exposes all 21 clips with the normal E preview" % cast_name)
		var rig := model.find_child("Skeleton3D", true, false) as Skeleton3D
		var note := rig.find_bone("PropCash")
		model.play_animation(&"HandOverMoney")
		animator.advance(0.25)
		animator.seek(2.1, true)
		var before := rig.get_bone_pose_scale(note).length()
		animator.seek(2.82, true)
		var after := rig.get_bone_pose_scale(note).length()
		_check(before > 0.8 and after < 0.05, "%s's cash prop follows the handoff cue (%.3f to %.3f)" % [cast_name, before, after])


func _check_office() -> void:
	var level := current_scene as Node3D
	var population := level.get_node("Population")
	var player := level.get_node("TestPlayer") as CharacterBody3D
	player.set_physics_process(false)
	await population.population_ready
	var actors: Array[AuirelAccountant] = []
	for cast_name: String in NAMES:
		actors.append(population.actors.get(StringName("accountant_" + cast_name.to_lower())) as AuirelAccountant)
	_check(actors.all(func(actor: AuirelAccountant) -> bool: return is_instance_valid(actor)),
		"Harold, Nina, and Victor load as office staff in Auirel")
	if actors.has(null):
		return
	var harold := actors[0]
	var nina := actors[1]
	var victor := actors[2]
	var nina_desk := level.get_node("Furniture/Office/WorkDesk") as PhysicsBody3D
	var harold_desk := level.get_node("Furniture/Office/SecondWorkDesk") as PhysicsBody3D
	var nina_chair := level.get_node("Furniture/Office/WorkChair") as PhysicsBody3D
	var harold_chair := level.get_node("Furniture/Office/SecondWorkChair") as PhysicsBody3D
	_check(not level.has_node("AccountantWorkstation") and nina.desk == nina_desk and harold.desk == harold_desk
		and nina._seat.chair == nina_chair and harold._seat.chair == harold_chair,
		"Nina and Harold use the two original computer desks and chairs")
	var keyboard := nina_desk.get_node("Model/WorkKeyboard") as Node3D
	var work_actions: Array[Dictionary] = [{}, {}, {}]
	var typing_contact := false
	for frame: int in 2450:
		await physics_frame
		for index: int in actors.size():
			work_actions[index][actors[index].current_action] = true
		if nina.current_action == &"Type" and nina._typing_hands[0].influence > 0.98:
			typing_contact = typing_contact or nina._typing_hands.all(
				func(hand: SkeletonIK3D) -> bool: return hand.target.origin.distance_to(keyboard.global_position) < 0.17)
	_check(work_actions[1].has_all([&"SitDown", &"Type", &"SitIdle", &"LedgerWrite"]) and typing_contact
		and nina.seat_phase == AuirelAccountant.SeatPhase.AT_DESK
		and nina.persona.global_position.distance_to(nina_chair.global_position) < 0.5,
		"Nina sits, types at the existing keyboard, and reviews her ledger")
	_check(work_actions[0].has_all([&"SitDown", &"CountCash", &"CheckBill", &"Calculator", &"LedgerWrite"])
		and harold.seat_phase == AuirelAccountant.SeatPhase.AT_DESK
		and harold.persona.global_position.distance_to(harold_chair.global_position) < 0.5,
		"Harold sits and cycles cash, calculator, and ledger work")
	_check(work_actions[2].has_all([&"CountCash", &"CheckBill", &"Calculator", &"LedgerWrite"])
		and victor.desk == null and victor.seat_phase == AuirelAccountant.SeatPhase.ON_FOOT
		and victor.global_position.distance_to(harold_desk.global_position) < 2.4,
		"Victor works on foot nearby")
	var original := player.global_transform
	player.global_position = Vector3(3.55, 0.185, -23.7)
	var result := player.move_and_collide(Vector3.LEFT * 7.65)
	_check(result == null, "The passage through the staff office remains walkable")
	player.global_transform = original

	_check(nina.get_prompt() == "E — Talk to Nina" and nina.interact(player)
		and nina.current_action == &"SitIdle", "Nina can speak while seated")
	var chair_positions := [nina_chair.global_position, harold_chair.global_position]
	population.react_to_explosion(Vector3(0.2, 0.1608, -23.9))
	var response: Array[Dictionary] = [{}, {}]
	for frame: int in 340:
		await physics_frame
		response[0][nina.current_action] = true
		response[1][harold.current_action] = true
	_check(response[0].has_all([&"StandUp", &"Shocked"]) and response[1].has_all([&"StandUp", &"Shocked"])
		and nina.seat_phase == AuirelAccountant.SeatPhase.ON_FOOT and harold.seat_phase == AuirelAccountant.SeatPhase.ON_FOOT,
		"Both seated accountants stand before reacting to an office alarm")
	_check(nina_chair.global_position.distance_to(chair_positions[0]) < 0.04
		and harold_chair.global_position.distance_to(chair_positions[1]) < 0.04,
		"The two original chairs stay in place through the alarm")
	await _frames(1250)
	_check(actors.all(func(actor: AuirelAccountant) -> bool: return actor.mode == &"routine")
		and nina.seat_phase == AuirelAccountant.SeatPhase.AT_DESK and harold.seat_phase == AuirelAccountant.SeatPhase.AT_DESK,
		"All three resume work once the office is quiet")


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
