extends SceneTree
## --headless --fixed-fps 60 --path . --script res://tests/arms_dealer_smoke.gd

const CLIPS: Array[StringName] = [
	&"Idle", &"Lookout", &"Beckon", &"Talk", &"CoatFlash", &"ShowPiece",
	&"Haggle", &"HandOver", &"TakeCash", &"Handshake", &"NoDeal", &"HandsUp",
	&"SetUpShop", &"ShopIdle", &"PackUp", &"Walk", &"Run",
]
const LOOPS: Array[StringName] = [&"Idle", &"Talk", &"Haggle", &"HandsUp", &"ShopIdle", &"Walk", &"Run"]
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	await _frames(4)
	var room := current_scene as NetworkWorld
	var actor := room.get_node("ArmsDealer") as Node3D
	var player := room.get_node("TestPlayer") as CharacterBody3D
	player.set_process(false)
	player.set_physics_process(false)
	var animator: AnimationPlayer = actor._animation_player
	var controller := actor.get_node("DamageHitboxes") as HumanoidHitboxController
	var skeleton := controller.get_skeleton()
	_check(actor.preview_clips == CLIPS, "All 17 imported clips are selectable in dealing/case/movement order")
	var texture_names: Array[StringName] = []
	for instance: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		if instance.mesh == null:
			continue
		for surface: int in instance.mesh.get_surface_count():
			var material := instance.mesh.surface_get_material(surface) as BaseMaterial3D
			if material != null and material.albedo_texture != null:
				texture_names.append(StringName(material.resource_name))
	_check(texture_names.has(&"M_CoatLeather") and texture_names.has(&"M_CargoPants") and texture_names.has(&"M_NoteFront"),
		"Embedded leather, clothing and cash textures import")
	for clip: StringName in CLIPS:
		_check(actor.play_animation(clip), "Select " + String(clip))
		animator.advance(0.2)
		var animation := animator.get_animation(animator.current_animation)
		_check((animation.loop_mode != Animation.LOOP_NONE) == LOOPS.has(clip), String(clip) + " retains its authored loop flag")
		var binding_ok := true
		var props_ok := true
		for fraction: float in [0.0, 0.25, 0.5, 0.75, 0.99]:
			var time := animation.length * fraction
			animator.seek(time, true)
			for track: int in animation.get_track_count():
				var path := animation.track_get_path(track)
				binding_ok = binding_ok and animator.get_node(animator.root_node).get_node_or_null(NodePath(path.get_concatenated_names())) != null
				if animation.track_get_type(track) == Animation.TYPE_SCALE_3D and path.get_subname_count() > 0:
					var bone := skeleton.find_bone(path.get_subname(0))
					if bone >= 0:
						props_ok = props_ok and skeleton.get_bone_pose_scale(bone).is_equal_approx(animation.scale_track_interpolate(track, time))
		_check(binding_ok and props_ok, String(clip) + " binds to the model and preserves prop/strap visibility")
		if animation.loop_mode == Animation.LOOP_NONE:
			animator.advance(animation.length + 0.3)
			await process_frame
			var expected := "ShopIdle" if clip == &"SetUpShop" else "Idle"
			_check(String(animator.current_animation).trim_suffix("_runtime") == expected, String(clip) + " settles into " + expected)
	actor.play_animation(&"SetUpShop")
	animator.advance(0.2)
	var setup := animator.get_animation(animator.current_animation)
	animator.seek(setup.length - 0.001, true)
	var open_case := skeleton.get_bone_global_pose(skeleton.find_bone("GuitarCase"))
	animator.advance(0.3)
	await _frames(15)
	var shop_case := skeleton.get_bone_global_pose(skeleton.find_bone("GuitarCase"))
	_check(open_case.origin.distance_to(shop_case.origin) < 0.02 and open_case.basis.get_rotation_quaternion().angle_to(shop_case.basis.get_rotation_quaternion()) < 0.03,
		"SetUpShop holds the open case on the ground without snapping it back onto his back")
	actor.play_animation(&"PackUp")
	animator.advance(0.2)
	animator.advance(animator.get_animation(animator.current_animation).length + 0.3)
	await _frames(15)
	_check(String(animator.current_animation).begins_with("Idle") and skeleton.get_bone_global_pose(skeleton.find_bone("GuitarCase")).origin.distance_to(shop_case.origin) > 0.5,
		"PackUp returns the case to his back and restores Idle")
	actor.reset_for_round(actor.global_transform)
	player.position = actor.position + Vector3(1.4, 0.05, 0)
	player.camera.look_at(actor.global_position + Vector3.UP * 0.95)
	await physics_frame
	player._request_interaction()
	_check(actor._preview_index == 1 and String(animator.current_animation).begins_with("Lookout"), "Normal E interaction reaches the new actor")
	actor.play_animation(&"Idle")
	animator.advance(0.2)
	animator.seek(0.0, true)
	controller.sync_hitboxes()
	var head: DamageHitbox
	for hitbox: DamageHitbox in controller._hitboxes:
		if hitbox.body_part == "head":
			head = hitbox
	var bounds := (head.get_node("Shape") as CollisionShape3D).shape.get_debug_mesh().get_aabb()
	var centre := head.global_transform * bounds.get_center()
	var shot := controller.intersect_shot(centre + Vector3(2, 0, 0), centre)
	_check(not shot.is_empty() and (shot.collider as DamageHitbox).body_part == "head", "Fitted head surfaces receive shots")
	var local_to_world := skeleton.global_transform
	var case_shot := controller.intersect_shot(local_to_world * Vector3(0, 1.0, -0.5), local_to_world * Vector3(0, 1.0, -0.22))
	_check(case_shot.is_empty(), "The guitar case is not included in the torso's damage surface")
	controller.spawn_injury_effect(centre, Vector3.RIGHT, head)
	actor.apply_weapon_damage(10, "neck")
	_check(actor._injuries.remaining >= 10 and not actor._injuries._wounds.is_empty(), "Shared injuries and delayed neck bleeding are active")
	actor.apply_weapon_damage(1000, "head")
	await _frames(2)
	_check(actor.is_dead() and actor.get_node("Ragdoll").is_active() and not actor.get_node("CollisionBody").interact(player),
		"Lethal damage creates the shared physical corpse and blocks previews")
	var spawn := actor.global_transform
	actor.position += Vector3(0.6, 0, 0.6)
	_check(room.restart_round(), "Whole-room restart succeeds with the new actor")
	await _frames(4)
	_check(not actor.is_dead() and actor._health == actor.maximum_health and actor.global_transform.is_equal_approx(spawn), "Restart restores authored position and health")
	_check(controller._wound_pool.is_empty() and actor._injuries._wounds.is_empty() and actor._injuries.remaining == 0, "Restart clears wounds and bleeding")
	_check(actor._preview_index == 0 and String(animator.current_animation).begins_with("Idle"), "Restart restores Idle and the closed case")
	print("Arms dealer smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
