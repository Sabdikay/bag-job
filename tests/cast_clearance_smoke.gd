extends SceneTree
## Checks authored cast placement against room collision over all preview clips.

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var room := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(room)
	current_scene = room
	for frame: int in 4:
		await physics_frame
	for actor_name: String in ["Officer", "SecurityGuard", "Bouncer"]:
		room.get_node(actor_name).patrol_enabled = false
	var floor_rids: Array[RID] = []
	for body: Node in room.find_children("*", "StaticBody3D", true, false):
		var shapes := body.find_children("*", "CollisionShape3D", false, false)
		if shapes.is_empty():
			continue
		var floor_only := true
		for shape: CollisionShape3D in shapes:
			var bounds: AABB = shape.global_transform * shape.shape.get_debug_mesh().get_aabb()
			floor_only = floor_only and bounds.end.y <= 0.06
		if floor_only:
			floor_rids.append((body as StaticBody3D).get_rid())
	for actor_name: String in ["JewelrySalesman", "MafiaBoss", "RegularCitizen", "StreetDealer", "RegularCitizen2", "Bouncer", "SecurityGuard", "SalesAssistant", "ArmsDealer", "SWATOperator", "Bouncer2", "UndercoverDetective", "Harold", "Nina", "Victor"]:
		var actor := room.get_node(actor_name) as Node3D
		var excluded: Array[RID] = floor_rids.duplicate()
		excluded.append(actor.get_node("CollisionBody").get_rid())
		var controller := actor.get_node("DamageHitboxes") as HumanoidHitboxController
		var skeleton := controller.get_skeleton()
		var body_shape := actor.get_node("CollisionBody/Shape") as CollisionShape3D
		_check_shape(room, body_shape.shape, body_shape.global_transform, excluded, actor_name + " standing body")
		var props: Dictionary = {}
		for mesh: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
			if not String(mesh.name).begins_with("CH_Prop") and mesh.name not in [&"CH_RingBox", &"CH_GuitarCase", &"CH_CaseLid", &"CH_CaseStrap"]:
				continue
			var binds: Array[int] = []
			for surface: int in mesh.mesh.get_surface_count():
				var arrays := mesh.mesh.surface_get_arrays(surface)
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
				var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
				for index: int in indices.size():
					if weights[index] > 0.0 and not binds.has(indices[index]):
						binds.append(indices[index])
			props[mesh] = binds
		for clip: StringName in actor.preview_clips:
			actor.play_animation(clip)
			actor._animation_player.advance(0.2)
			var animation: Animation = actor._animation_player.get_animation(actor._animation_player.current_animation)
			for fraction: float in [0.0, 0.25, 0.5, 0.75, 0.95]:
				actor._animation_player.seek(animation.length * fraction, true)
				controller.sync_hitboxes()
				for hitbox: DamageHitbox in controller._hitboxes:
					var shape := hitbox.get_node("Shape") as CollisionShape3D
					_check_shape(room, shape.shape, shape.global_transform, excluded, actor_name + "/" + String(clip) + "/" + hitbox.body_part)
				for mesh: MeshInstance3D in props:
					for bind: int in props[mesh]:
						var bone := skeleton.find_bone(mesh.skin.get_bind_name(bind))
						var pose := skeleton.global_transform * skeleton.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(bind)
						var bounds: AABB = pose * mesh.get_aabb()
						if bounds.size.length() < 0.005:
							continue # Authored hidden-prop scale.
						var box := BoxShape3D.new()
						box.size = bounds.size.max(Vector3.ONE * 0.002)
						_check_shape(room, box, Transform3D(Basis.IDENTITY, bounds.get_center()), excluded, actor_name + "/" + String(clip) + "/" + String(mesh.name))
		print("Checked all poses and props: " + actor_name)
	print("Cast clearance smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_shape(room: Node3D, shape: Shape3D, pose: Transform3D, excluded: Array[RID], description: String) -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = pose
	query.exclude = excluded
	query.collision_mask = 5
	query.margin = 0.015
	for hit: Dictionary in room.get_world_3d().direct_space_state.intersect_shape(query, 16):
		push_error("FAIL: %s overlaps %s" % [description, hit.collider.get_path()])
		_failures += 1
