extends SceneTree
## Two processes: -- --npc-host / --npc-client (real ENet; no Steam required).

const PORT: int = 17946
const INITIAL_GENERATION: int = 3
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host: bool = "--npc-host" in OS.get_cmdline_user_args()
	var world := (load("res://scenes/greybox_test_room.tscn") as PackedScene).instantiate() as NetworkWorld
	root.add_child(world)
	current_scene = world
	await process_frame
	# Simulate a late join: host NPC reset count differs from the fresh guest.
	world.round_generation = INITIAL_GENERATION if host else 0
	if host:
		world.get_node("Officer")._reset_generation = INITIAL_GENERATION
	_check((world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)) == OK, "ENet starts")
	var npc := world.get_node("Officer") as Node3D
	var ragdoll := npc.get_node("Ragdoll") as HumanoidRagdoll
	npc.patrol_enabled = false
	var rendered_head: Array[Transform3D] = [Transform3D.IDENTITY]
	ragdoll._skeleton.skeleton_updated.connect(func() -> void:
		rendered_head[0] = ragdoll._skeleton.get_bone_global_pose(ragdoll._bodies[3].get_bone_id())
	)
	var phase: int = 0
	var ticks: int = 0
	var start: Vector3
	var requested: bool = false
	var finished: bool = false
	for frame: int in 900:
		var guest: CharacterBody3D
		for actor: CharacterBody3D in world._peer_players.values():
			actor.set_physics_process(false)
			actor.set_process(false)
			if actor.owner_peer_id != 1:
				guest = actor
		if guest != null:
			ticks += 1
			var head: PhysicalBone3D = ragdoll._bodies[3]
			if host:
				if phase == 0:
					npc.position = Vector3(0, 0, 2)
					npc.apply_weapon_damage(1000.0, "head")
					phase = 1
					ticks = 0
				elif phase == 1:
					guest.position = Vector3(head.global_position.x, 0, head.global_position.z + 1.5)
					guest.camera.look_at(head.global_position)
					if ragdoll._drag_actor == guest:
						_check(true, "Host validates guest corpse interaction")
						start = ragdoll._bodies[0].global_position
						phase = 2
						ticks = 0
				elif phase == 2:
					guest.position.z += 0.02
					if ticks > 150:
						_check(ragdoll._bodies[0].global_position.distance_to(start) > 0.25, "Guest drag moves host physics")
						_check(world.restart_round(), "Host restarts during active guest dragging")
						phase = 3
						ticks = 0
				elif phase == 3 and ticks > 60:
					_check(not npc.is_dead() and not ragdoll.is_active() and guest._dragged_corpse == null, "Host reset clears corpse and drag ownership")
					finished = true
					break
			else:
				if world.round_generation == INITIAL_GENERATION and ragdoll.is_active() and ticks > 180 and not requested:
					_check(rendered_head[0].origin.distance_to(ragdoll.get_bone_pose(head.get_bone_id()).origin) < 0.1, "Guest skinning pass uses the replicated corpse pose")
					_check(npc.is_dead() and head.global_position.y < 0.8, "Guest receives the fallen physical pose")
					guest.position = Vector3(head.global_position.x, 0, head.global_position.z + 1.5)
					guest.camera.look_at(head.global_position)
					guest.interaction_ray.force_raycast_update()
					var body := guest.interaction_ray.get_collider() as CorpseBone
					_check(body != null, "Guest ray can target a replicated corpse")
					if body != null:
						_check(not ragdoll.try_drag(guest, body), "Guest cannot grant itself ownership")
						world.request_interaction(body)
					requested = true
				elif guest._dragged_corpse == ragdoll and phase == 0:
					_check(true, "Guest receives confirmed drag ownership for its release prompt")
					phase = 1
				elif world.round_generation == INITIAL_GENERATION + 1:
					_check(phase == 1 and requested, "Guest observed its confirmed drag before reset")
					_check(not npc.is_dead() and not ragdoll.is_active() and guest._dragged_corpse == null, "Guest reset clears corpse and drag ownership")
					# An old unreliable pose must not resurrect a corpse after restart.
					var old_poses: Array[Transform3D] = []
					old_poses.resize(ragdoll._bodies.size())
					ragdoll._receive_pose(INITIAL_GENERATION, Transform3D.IDENTITY, old_poses, NodePath())
					_check(not ragdoll.is_active(), "Guest rejects stale corpse snapshots after restart")
					finished = true
					await create_timer(1.5).timeout
					break
		await create_timer(0.016).timeout
	_check(finished, "Network corpse scenario completes")
	world.leave_session(false)
	world.queue_free()
	await process_frame
	await process_frame
	print("NPC ragdoll %s network smoke: %s" % ["host" if host else "client", "PASS" if failures == 0 else "FAIL"])
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)
