extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/npc_view_shot_smoke.gd

const ACTORS := [
	"officer", "security_guard", "bouncer", "sales_assistant", "jewelry_salesman",
	"mafia_boss", "regular_citizen", "regular_citizen_2", "street_dealer", "arms_dealer"
]
const PLAYER := preload("res://scenes/player/test_player.tscn")
const PISTOL := preload("res://scenes/objects/pistol_weapon.tscn")
const RIFLE := preload("res://scenes/objects/ar15_weapon.tscn")
const REVOLVER := preload("res://scenes/objects/revolver_weapon.tscn")
const EXPECTED_DAMAGE: Dictionary[String, float] = {
	"upper_torso": 27.0, "lower_torso": 20.0, "left_arm": 15.0, "right_leg": 15.0, "neck": 70.0,
}
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var player := PLAYER.instantiate() as CharacterBody3D
	world.add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	player.equip_pistol(PISTOL.instantiate())
	player.equip_pistol(RIFLE.instantiate())
	player.equip_pistol(REVOLVER.instantiate())
	for actor_name: String in ACTORS:
		var actor := (load("res://scenes/characters/%s.tscn" % actor_name) as PackedScene).instantiate() as Node3D
		actor.patrol_enabled = false
		world.add_child(actor)
		var animation: AnimationPlayer = actor._animation_player
		animation.advance(0.0)
		animation.pause()
		var controller := actor.get_node("DamageHitboxes") as HumanoidHitboxController
		controller.sync_hitboxes()
		for part: String in ["head", "upper_torso", "lower_torso", "left_arm", "right_arm", "left_leg", "right_leg"]:
			_check(not _find_surface(controller, part).is_empty(), "%s has a fitted %s surface" % [actor_name, part])

		if actor_name in ["officer", "security_guard"]:
			_check(not _find_surface(controller, "neck").is_empty(), "%s has a fitted neck surface" % actor_name)
			for slot: int in [player.QuickSlot.RIFLE, player.QuickSlot.SIDEARM, player.QuickSlot.SIDEARM]:
				player.server_select_quick_slot(slot)
				# This test drives the view manually to hold the firing pose.
				player._advance_weapon_switch(1.0)
				player._advance_weapon_switch(1.0)
				for aiming: bool in [false, true]:
					for part: String in EXPECTED_DAMAGE:
						var surface := _find_surface(controller, part)
						if surface.is_empty():
							continue
						await _shoot(player, actor, controller, surface, aiming)
		actor.queue_free()
		await process_frame
	print("NPC view shots: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _find_surface(controller: HumanoidHitboxController, part: String) -> Dictionary:
	var hitbox := controller.get_hitbox_by_part(part)
	var shape := hitbox.get_node("Shape") as CollisionShape3D
	var centre := shape.global_transform * shape.shape.get_debug_mesh().get_aabb().get_center()
	for direction: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
		var across := direction.cross(Vector3.UP)
		for y: int in range(-2, 3):
			for x: int in range(-2, 3):
				var point := centre + (Vector3.UP * y + across * x) * 0.035
				var eye := point + direction * 0.60
				var hit := controller.intersect_shot(eye, point - direction * 0.5)
				if not hit.is_empty() and hit.collider.body_part == part:
					return {"eye": eye, "point": hit.position, "normal": hit.normal, "hitbox": hit.collider}
	return {}


func _shoot(player: CharacterBody3D, actor: Node3D, controller: HumanoidHitboxController, surface: Dictionary, aiming: bool) -> void:
	var camera: Camera3D = player.camera
	var mount: PistolAim = player.pistol_mount
	var weapon: PistolWeapon = player._pistol
	weapon.deactivate()
	weapon.activate(player)
	var ammo_before := weapon.capture_travel_state().ammo
	camera.global_position = surface.eye
	camera.look_at(surface.point)
	mount.reset_aim()
	mount.update_pose(1.0, aiming)
	var health: float = actor.get_health()
	var mark_count := controller._wound_pool.size()
	await physics_frame
	player._handle_captured_fire_press()
	player._handle_fire_release()
	# The pistol fires from an animation event, so wait on rendered frames as
	# well as physics. A busy renderer can batch several physics ticks.
	for frame: int in 40:
		await process_frame
		if weapon.capture_travel_state().ammo < ammo_before:
			break
	await process_frame
	var hitbox := surface.hitbox as DamageHitbox
	var label := "%s %s %s %s" % [actor.name, weapon.display_name, "ADS" if aiming else "hip", hitbox.body_part]
	var damage := EXPECTED_DAMAGE[hitbox.body_part]
	if weapon is RevolverWeapon and hitbox.body_part in ["upper_torso", "lower_torso"]:
		damage = 35.0
	var expected_marks := mini(mark_count + 1, HumanoidHitboxController.MAX_WOUNDS_PER_CHARACTER)
	_check(is_equal_approx(health - float(actor.get_health()), damage) and controller._wound_pool.size() == expected_marks,
		"%s deals %s HP and leaves a mark" % [label, damage])
	if hitbox.body_part == "neck":
		_check(not actor.is_dead() and actor._injuries.remaining > 0.0,
			"%s leaves the NPC alive with an active bleed timer" % label)
		actor._injuries.stop_bleeding()
	if not controller._wound_pool.is_empty():
		var mark := controller._wound_pool[-1]
		var anchor: Dictionary = controller._wound_anchors[mark]
		var vertices: PackedInt32Array = anchor.vertices
		var patch: PackedVector3Array = mark.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var rig := controller.get_skeleton()
		var max_gap := 0.0
		for index in mini(vertices.size(), patch.size()):
			var skin_point := rig.to_global(controller._skinned_vertex(anchor.source, vertices[index]))
			max_gap = maxf(max_gap, mark.to_global(patch[index]).distance_to(skin_point))
		_check(mark.get_parent() == hitbox and mark.is_visible_in_tree() and patch.size() >= 3
			and patch.size() == vertices.size() and max_gap < 0.004,
			"%s mark is visible and its vertices follow the struck skin" % label)
	# Keep the same frozen pose for every comparison without accumulating damage.
	actor._health = actor.maximum_health


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
