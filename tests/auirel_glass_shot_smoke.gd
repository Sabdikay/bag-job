extends SceneTree
## A single gameplay shot can hit both glazing and a character beyond it.

const OFFICER := preload("res://scenes/characters/officer.tscn")
const WINDOW := preload("res://scenes/objects/auirel_breakable_window.tscn")
const DOORS := preload("res://scenes/objects/auirel_front_doors.tscn")
const WEAPONS: Array[PackedScene] = [
	preload("res://scenes/objects/pistol_weapon.tscn"),
	preload("res://scenes/objects/ar15_weapon.tscn"),
	preload("res://scenes/objects/revolver_weapon.tscn"),
]

var _fixture: Node3D
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for weapon_scene: PackedScene in WEAPONS:
		await _check_glass(weapon_scene)
	await _check_door(false)
	await _check_door(true)
	print("Auirel glass shot smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _prepare(weapon_scene: PackedScene) -> PistolWeapon:
	_fixture = Node3D.new()
	root.add_child(_fixture)
	current_scene = _fixture
	var shooter := CharacterBody3D.new()
	_fixture.add_child(shooter)
	var weapon := weapon_scene.instantiate() as PistolWeapon
	shooter.add_child(weapon)
	weapon.activate(shooter)
	weapon.shot_audio.stream = null
	return weapon


func _check_glass(weapon_scene: PackedScene) -> void:
	var weapon := _prepare(weapon_scene)
	var officer := _spawn_officer()
	await _frames()
	var head := _head_center(officer)
	var near_window := _add_window(head + Vector3.BACK * 2.0)
	var far_window := _add_window(head + Vector3.BACK * 0.95)
	var behind_officer := _add_window(head + Vector3.FORWARD * 0.55)
	var wall := _add_block(_fixture, head + Vector3.BACK * 2.45)
	var confirmed: Array[String] = []
	weapon.hit_confirmed.connect(confirmed.append)
	await _frames()
	var eye := head + Vector3.BACK * 3
	var bore := Transform3D(Basis.IDENTITY, head + Vector3.BACK * 1.6)
	weapon._on_fired(bore, bore.origin, eye, Vector3.FORWARD)
	_check(not near_window.broken and not far_window.broken and not officer.is_dead(), "%s stops at solid cover before two windows" % weapon.display_name)
	wall.queue_free()
	await _frames()
	weapon._on_fired(bore, bore.origin, eye, Vector3.FORWARD)
	_check(near_window.broken and far_window.broken and confirmed == ["head"] and officer.is_dead(),
		"%s breaks both windows and registers the original headshot" % weapon.display_name)
	_check(not behind_officer.broken, "%s leaves glass beyond the target intact" % weapon.display_name)
	await _release_fixture()


func _check_door(blocked: bool) -> void:
	var weapon := _prepare(WEAPONS[0])
	var officer := _spawn_officer()
	await _frames()
	var head := _head_center(officer)
	var doors := DOORS.instantiate() as Node3D
	_fixture.add_child(doors)
	var left := doors.get_node("LeftHinge") as AuirelFrontDoorLeaf
	doors.global_position += head + Vector3.BACK - left.get_glass_collision().global_position
	var solid_surface: MeshInstance3D
	if blocked:
		# Another shape in the same physics body must still stop the shot.
		var block := _add_block(left, head + Vector3.BACK * 0.55)
		var box := BoxMesh.new()
		box.size = (block.shape as BoxShape3D).size
		solid_surface = MeshInstance3D.new()
		solid_surface.mesh = box
		block.add_child(solid_surface)
	await _frames()
	var shot := Transform3D(Basis.IDENTITY, head + Vector3.BACK * 2.75)
	weapon._on_fired(shot)
	_check(left.glass_broken, "The shot shatters the door pane")
	if blocked:
		_check(not officer.is_dead(), "A solid shape on the same door body still stops that shot")
		var mark := weapon._impact_pool[0]
		var impact := weapon._surface_impacts.get(mark) as PistolWeapon.SurfaceImpact
		_check(mark.visible and impact != null and impact.visual == solid_surface,
			"The shot leaves its mark on the solid surface behind the broken pane")
	else:
		_check(officer.is_dead(), "A shot without aim input hits the officer through the door pane")
	await _release_fixture()


func _spawn_officer() -> Node3D:
	var officer := OFFICER.instantiate() as Node3D
	officer.patrol_enabled = false
	_fixture.add_child(officer)
	return officer


func _head_center(officer: Node3D) -> Vector3:
	var controller := officer.get_node("DamageHitboxes") as HumanoidHitboxController
	controller.sync_hitboxes()
	var shape := controller.get_hitbox_by_part("head").get_node("Shape") as CollisionShape3D
	return shape.global_transform * shape.shape.get_debug_mesh().get_aabb().get_center()


func _add_window(center: Vector3) -> AuirelBreakableWindow:
	var pane := WINDOW.instantiate() as AuirelBreakableWindow
	pane.position = center
	_fixture.add_child(pane)
	return pane


func _add_block(parent: Node3D, center: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var volume := BoxShape3D.new()
	volume.size = Vector3(0.42, 0.5, 0.1)
	shape.shape = volume
	if parent is PhysicsBody3D:
		parent.add_child(shape)
	else:
		var obstacle := StaticBody3D.new()
		obstacle.add_child(shape)
		parent.add_child(obstacle)
	shape.global_position = center
	return shape


func _release_fixture() -> void:
	for player: AudioStreamPlayer3D in _fixture.find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
	await _frames()
	_fixture.queue_free()
	await _frames()


func _frames() -> void:
	for index: int in 3:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
