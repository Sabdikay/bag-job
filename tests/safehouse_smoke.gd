extends SceneTree
## godot --headless --path . --script res://tests/safehouse_smoke.gd

const SAFEHOUSE := "res://scenes/levels/safehouse.tscn"
const AUIREL := "res://scenes/levels/auirel.tscn"
const TEST_ROOM := "res://scenes/greybox_test_room.tscn"

var _failures := 0
var _player: CharacterBody3D
var _camera: Camera3D
var _ray: RayCast3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(70.0).timeout.connect(func() -> void:
		push_error("Safehouse smoke check timed out")
		quit(1))
	if change_scene_to_file(TEST_ROOM) != OK:
		quit(1)
		return
	await scene_changed
	var room := current_scene as NetworkWorld
	room.play_offline()
	var test_player := room.get_node("TestPlayer") as CharacterBody3D
	var sidearm := room.get_node("Props/WeaponWall/M1911Pickup") as PistolPickup
	var rifle := room.get_node("Props/WeaponWall/HK416Pickup") as PistolPickup
	var reference_mounts: Array[Vector3] = [
		room.get_node("Props/WeaponWall/Hooks/HK416Stock").position,
		room.get_node("Props/SMGWeaponWall/UpperRight/FrontSupport").position,
		room.get_node("Props/ShotgunWeaponWall/Lower/RearSupport").position,
	]
	_check(sidearm.interact(test_player, false) and rifle.interact(test_player, false),
		"Player equips the Test Room weapons")
	test_player.server_set_weapon_module(HK416Model.Module.REFLEX, true)
	await _use_travel_button("%SafehouseButton", "Перейти в Safehouse", SAFEHOUSE)
	var level := current_scene
	_player = level.get_node("TestPlayer")
	_camera = _player.get_node("Camera3D")
	_ray = _camera.get_node("InteractionRay")
	_check(_player.owns_weapon(PistolWeapon.Kind.M1911) and _player.owns_weapon(PistolWeapon.Kind.HK416),
		"Test Room weapons travel into Safehouse")
	await _frames(15)
	_check(_player.is_on_floor(), "Player spawns on the garage slab")
	_player.set_physics_process(false)
	_check(ProjectSettings.get_setting("application/run/main_scene") == TEST_ROOM,
		"Test Room remains the default scene")

	await _check_doors(level)
	_check_garage(level)
	_check_crew_lineup(level)
	_check_armory(level, reference_mounts)
	_check_planning_board(level)
	await _check_lounge(level)
	await _check_mission(level)
	await _use_travel_button("%TravelButton", "Вернуться в Test Room", TEST_ROOM)
	var returning := current_scene.get_node("TestPlayer") as CharacterBody3D
	_check(returning.owns_weapon(PistolWeapon.Kind.M1911) and returning.owns_weapon(PistolWeapon.Kind.HK416),
		"Both weapons travel back to Test Room")
	# The returning sidearms sample their idle muzzle poses on the next two frames.
	for frame: int in 3:
		await process_frame
	unload_current_scene()
	await _frames(4)
	print("Safehouse smoke check: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_doors(level: Node) -> void:
	var doors: Array[AuirelRearDoors] = [
		level.get_node("Structure/LoungePartitionDoor"),
		level.get_node("Structure/PlanningPartitionDoor"),
		level.get_node("Structure/ArmoryDoor"),
	]
	for door: AuirelRearDoors in doors:
		var center := door.global_position
		var normal := door.global_basis.z
		var start := center + normal * 0.93
		var finish := center - normal * 0.93
		var space := door.get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(start + Vector3.UP, finish + Vector3.UP)
		_check(space.intersect_ray(query).is_empty(), "%s has a clear passage when open" % door.name)
		_player.global_position = start + normal * 0.84
		_check(door.request_toggle(_player), "%s accepts the normal door action" % door.name)
		await _frames(48)
		_check(is_zero_approx(door.open_fraction) and not space.intersect_ray(query).is_empty(),
			"%s blocks passage when closed" % door.name)
		door.request_toggle(_player)
		await _frames(48)


func _check_garage(level: Node) -> void:
	var trolley := level.get_node("Garage/ToolTrolley") as PhysicalFurniture
	_check(trolley.display_name == "тележка с инструментами" and trolley.keep_upright,
		"The garage trolley has its own interaction name and upright physics settings")
	var gate := level.get_node("Structure/Gate") as StaticBody3D
	var space := gate.get_world_3d().direct_space_state
	var gate_query := PhysicsRayQueryParameters3D.create(Vector3(-4.17, 1.0, 7.68), Vector3(-4.17, 1.0, 9.4))
	_check(space.intersect_ray(gate_query).get("collider") == gate
		and not gate.has_method("interact") and not level.has_node("Garage/GateSwitch"),
		"The garage shutter is a solid static barrier")
	var floor_query := PhysicsRayQueryParameters3D.create(Vector3(-2.40, .7, 7.78), Vector3(-2.40, -.3, 7.78))
	_check(space.intersect_ray(floor_query).get("collider") == level.get_node("Structure/GarageSlabExtension"),
		"The garage extension has a walkable floor")
	_check(_route_clear([
		Vector3(0.11, .06, 4.76), Vector3(0.11, .06, 1.18),
		Vector3(-5.04, .06, 1.18), Vector3(-5.04, .06, -1.71),
	]), "Player capsule fits from the garage spawn through the lounge doorway")
	_check(_route_clear([
		Vector3(-2.43, .06, 4.76), Vector3(-2.43, .06, 7.78),
		Vector3(-6.02, .06, 7.78), Vector3(-6.02, .06, 1.52),
	]), "Player capsule can walk around the back and west side of the parked car")


func _check_armory(level: Node, reference_mounts: Array[Vector3]) -> void:
	var armory := level.get_node("Armory")
	var pickups := armory.find_children("*", "Area3D", true, false).filter(
		func(node: Node) -> bool: return node is PistolPickup)
	_check(pickups.is_empty() and not armory.has_node("Workbench") and not armory.has_node("WorkbenchFrame"),
		"Armory shelves are empty and the workbench is gone")
	var mounts: Array[Vector3] = [
		armory.get_node("Rack/MainMounts/HK416Stock").position,
		armory.get_node("Rack/SMGMounts/UpperRight/FrontSupport").position,
		armory.get_node("Rack/ShotgunMounts/Lower/RearSupport").position,
	]
	_check(mounts == reference_mounts and not armory.has_node("StatusLight"),
		"Armory mounts match Test Room and the unmotivated red light is removed")
	_check(_route_clear([Vector3(5.36, .06, 1.48), Vector3(5.36, .06, -1.72)]),
		"Player capsule fits through the planning entrance from the armory")


func _check_crew_lineup(level: Node) -> void:
	var lineup := level.get_node("Garage/CrewLineup") as Node3D
	var crew := lineup.get_node("Crew")
	var names: Array[StringName] = []
	for model: Node3D in crew.get_children():
		names.append(model.name)
		var rig := model.find_child("Skeleton3D", true, false) as Skeleton3D
		var waist := rig.get_bone_global_pose(rig.find_bone(&"Hips")).origin
		var left := rig.get_bone_global_pose(rig.find_bone(&"LeftHand")).origin - waist
		var right := rig.get_bone_global_pose(rig.find_bone(&"RightHand")).origin - waist
		_check(left.x > 0.06 and right.x < -0.06 and left.z > 0.10 and right.z > 0.10
			and absf(left.y) < 0.2 and absf(right.y) < 0.2, "%s stands with both hands at waist height" % model.name)
		var query := PhysicsRayQueryParameters3D.create(lineup.to_global(Vector3(0, 1.55, 3.2)),
			model.to_global(Vector3(0, 1.5, 0.18)), 1, [_player.get_rid()])
		_check(lineup.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),
			"Garage approach has a clear view of " + String(model.name))
	_check(names == [&"CoolGuy", &"HeistRobber", &"Dex", &"Cole"]
		and lineup.find_children("*", "CollisionObject3D", true, false).is_empty(),
		"The four display models share a clear walking aisle")


func _check_planning_board(level: Node) -> void:
	var board := level.get_node("Planning/DossierBoard") as Node3D
	var window := level.get_node("Structure/PlanningClerestory") as Node3D
	var post := level.get_node("Structure/UprightWeb4") as Node3D
	_check(board.has_node("MainBuildingPhoto") and board.has_node("FrontEntrancePhoto")
		and board.has_node("ServiceEntrancePhoto") and not board.has_node("DistrictMap"),
		"The planning board shows the storefront and two entrances")
	_check(board.position.y + 0.70 < window.position.y - 0.76
		and absf(post.position.x - board.position.x) > 1.45,
		"The board is below the window and the column clears its face")


func _route_clear(points: Array[Vector3]) -> bool:
	for i: int in range(points.size() - 1):
		var from := Transform3D(Basis.IDENTITY, points[i])
		if _player.test_move(from, points[i + 1] - points[i]):
			return false
	return true


func _check_lounge(level: Node) -> void:
	var music := level.get_node("Audio/Music") as AudioStreamPlayer
	var track := music.stream as AudioStreamOggVorbis
	_check(music.playing and music.bus == &"Music" and track != null and track.loop
		and track.resource_path == "res://assets/audio/music/safehouse_v2.ogg",
		"The supplied Safehouse soundtrack autoplays and loops on the Music bus")
	var rain := level.get_node("Audio/WestRain") as AudioStreamPlayer3D
	_check(rain.playing and rain.bus == &"SafehouseAmbience" and rain.stream.get("loop"),
		"Spatial ambience loops on its own bus")
	var tv := level.get_node("Lounge/TVSwitch") as Area3D
	await _aim_and_use(tv, Vector3(-3.23, .015, -3.53))
	_check(not level.get_node("Lounge/Television/Screen").visible, "TV screen switches off")
	var light_switch := level.get_node("Lounge/LightSwitch") as Area3D
	await _aim_and_use(light_switch, Vector3(-4.01, .015, -1.59))
	_check(not level.get_node("Lounge/Practicals").visible, "Lounge switch disables its practicals")
	var table := level.get_node("Lounge/CoffeeTable") as PhysicalFurniture
	var can := table.get_node("EmptyCan") as PhysicalFurniture
	var couch := level.get_node("Lounge/Couch") as PhysicalFurniture
	_check(can.get_mode_for(_player) == PhysicalFurniture.Mode.LIFT and
		couch.get_mode_for(_player) == PhysicalFurniture.Mode.DRAG, "Furniture uses the shared lift and drag modes")
	var initial_table_position := table.global_position
	var can_on_table := can.position
	await _aim_and_use(table, Vector3(-3.91, .015, -3.17), Vector3.UP * 0.43)
	for step: int in 22:
		_player.global_position.x += 0.017
		await physics_frame
	_check(table.hold_mode == PhysicalFurniture.Mode.DRAG
		and table.global_position.distance_to(initial_table_position) > 0.10
		and can.global_position.is_equal_approx(table.to_global(can_on_table)),
		"The can follows the moving coffee table")
	_player.call("_request_interaction")
	await _frames(8)
	var feet := table.to_global(Vector3(1.09, 0, -0.16))
	feet.y = 0.015
	await _aim_and_use(can, feet, Vector3.UP * 0.07)
	_check(can.hold_mode == PhysicalFurniture.Mode.LIFT and can.top_level and not can.freeze,
		"E lifts and frees the can from the table")
	_player.call("_request_interaction")
	var cushion := couch.get_node("Cushion") as Node3D
	var cushion_pose := cushion.transform
	await _aim_and_use(couch, Vector3(-3.87, .015, -4.72), Vector3.UP * 0.60)
	for step: int in 18:
		_player.global_position.x += 0.016
		await physics_frame
	_check(couch.hold_mode == PhysicalFurniture.Mode.DRAG
		and couch.global_basis.y.dot(Vector3.UP) > 0.999
		and cushion.transform.is_equal_approx(cushion_pose),
		"The couch stays upright during floor drag and its cushions stay fixed")
	_player.call("_request_interaction")


func _check_mission(level: Node) -> void:
	var terminal := level.get_node("MissionTerminal") as CanvasLayer
	var computer := level.get_node("Planning/Computer") as Area3D
	await _aim_and_use(computer, Vector3(4.05, .015, -3.56))
	_check(terminal.visible, "Computer opens the Auirel dossier")
	if not terminal.visible:
		return
	var settings := root.get_node("SettingsMenu") as CanvasLayer
	var loading := settings.get_node("LoadingOverlay") as Control
	(terminal.get_node("%Launch") as Button).pressed.emit()
	await scene_changed
	while loading.visible:
		await process_frame
	_check(current_scene.scene_file_path == AUIREL and not paused, "Dossier uses the existing Auirel loader")
	var arriving := current_scene.get_node("TestPlayer") as CharacterBody3D
	_check(arriving.owns_weapon(PistolWeapon.Kind.HK416), "Equipment travels to Auirel")
	await _use_travel_button("%TravelButton", "Вернуться в Safehouse", SAFEHOUSE)
	arriving = current_scene.get_node("TestPlayer") as CharacterBody3D
	var state: PistolWeapon.TravelState = arriving.capture_travel_weapon()
	_check(state != null and state.kind == PistolWeapon.Kind.HK416 and (state.module_mask & HK416Model.Module.REFLEX) != 0,
		"The selected weapon and its installed optic survive the round trip")


func _use_travel_button(path: NodePath, label: String, destination: String) -> void:
	var settings := root.get_node("SettingsMenu") as CanvasLayer
	settings.call("open_settings")
	var button := settings.get_node(path) as Button
	var loading := settings.get_node("LoadingOverlay") as Control
	_check(button.is_visible_in_tree() and not button.disabled and button.text == label,
		"Settings offers " + label)
	button.pressed.emit()
	await scene_changed
	while loading.visible:
		await process_frame
	_check(current_scene.scene_file_path == destination and not paused, "Menu travel reaches " + destination)


func _aim_and_use(target: Node3D, feet: Vector3, offset := Vector3.ZERO) -> void:
	_player.global_position = feet
	await _frames(2)
	_camera.look_at(target.global_position + offset)
	_ray.force_raycast_update()
	_check(_ray.get_collider() == target, "Player can aim at %s (hit %s)" % [target.name, _ray.get_collider()])
	_player.call("_request_interaction")


func _frames(count: int) -> void:
	for index: int in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
