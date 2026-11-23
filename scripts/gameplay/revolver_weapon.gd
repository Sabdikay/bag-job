class_name RevolverWeapon
extends PistolWeapon

const TORSO_DAMAGE := 35.0
const AIM_KICK := Vector2(3.3, 4.3) * (PI / 180.0)
const AIM_KICK_LIMIT := Vector2(8.0, 16.0) * (PI / 180.0)
const AIM_YAW_RETURN_THRESHOLD := deg_to_rad(4.2)
const AIM_HOLD_TIME := 0.27
const AIM_RECOVERY := deg_to_rad(6.0)
const CASE_FLOOR_LIFETIME := 8.0
const CASE_FLOOR_PADDING := 0.006

@onready var revolver: CartoonRevolver = $Recoil/CartoonRevolver
@onready var cylinder_audio: AudioStreamPlayer3D = $CylinderAudio
@onready var dry_fire_audio: AudioStreamPlayer3D = $DryFireAudio
@onready var muzzle_smoke: CPUParticles3D = $MuzzleSmoke

var _aim_hold: float = 0.0
var _aim_recoil_random := RandomNumberGenerator.new()


func _ready() -> void:
	super._ready()
	revolver.fired.connect(_on_revolver_shot)
	revolver.dry_fired.connect(func() -> void: dry_fire_audio.play())
	revolver.cocked.connect(_play_cocking)
	revolver.ammo_changed.connect(ammo_changed.emit)
	revolver.reload_started.connect(func() -> void: loading_audio.play())
	revolver.cases_released.connect(_on_cases_released)
	revolver.cylinder_spun.connect(func() -> void: cylinder_audio.play())
	muzzle_smoke.finished.connect(muzzle_smoke.hide)


func activate(actor: CharacterBody3D) -> void:
	super.activate(actor)
	revolver.restore_load(CartoonRevolver.FULL_CYLINDER, 0)


func deactivate() -> void:
	super.deactivate()
	_aim_hold = 0.0
	cylinder_audio.stop()
	dry_fire_audio.stop()
	revolver.restore_load(CartoonRevolver.FULL_CYLINDER, 0)


func clear_round_effects() -> void:
	super.clear_round_effects()
	muzzle_smoke.emitting = false
	muzzle_smoke.hide()


func capture_travel_state() -> TravelState:
	var state := TravelState.new(kind, revolver.ammo, false)
	state.chamber_mask = revolver.live_mask
	state.spent_chamber_mask = revolver.spent_mask
	state.cylinder_index = revolver.chamber
	return state


func restore_travel_state(state: TravelState) -> void:
	revolver.restore_load(state.chamber_mask, state.cylinder_index, state.spent_chamber_mask)


func is_firing_or_reloading() -> bool:
	return revolver.is_busy()


func pull_trigger() -> void:
	if multiplayer.is_server() and is_active():
		revolver.fire()


func release_trigger() -> void:
	pass


func cancel_trigger() -> void:
	revolver.cancel_action()
	loading_audio.stop()
	cocking_audio.stop()
	cylinder_audio.stop()
	dry_fire_audio.stop()


func reload() -> void:
	if multiplayer.is_server() and is_active():
		revolver.reload()


func toggle_fire_mode() -> String:
	return "Hammer cocking" if multiplayer.is_server() and is_active() and revolver.cock() else ""


func get_right_hand_target() -> Transform3D:
	return (revolver.global_transform * revolver.wrist_in_model(false)).orthonormalized()


func get_reload_hand_weight() -> float:
	return revolver.reload_hand_weight()


func get_reload_hand_target() -> Transform3D:
	return (revolver.global_transform * revolver.wrist_in_model(true)).orthonormalized()


func _damage_for_hitbox(hitbox: DamageHitbox) -> float:
	if hitbox.body_part in ["upper_torso", "lower_torso"]:
		return TORSO_DAMAGE
	return super._damage_for_hitbox(hitbox)


func _physics_process(delta: float) -> void:
	var recovery_time := maxf(0.0, delta - _aim_hold)
	_aim_hold = maxf(0.0, _aim_hold - delta)
	motion.aim_recoil = motion.aim_recoil.move_toward(Vector2.ZERO, AIM_RECOVERY * recovery_time)


func _on_revolver_shot(muzzle: Transform3D) -> void:
	if is_active() and multiplayer.is_server():
		muzzle_smoke.global_transform = muzzle.orthonormalized()
		muzzle_smoke.show()
		muzzle_smoke.restart()
		muzzle_smoke.emitting = true
		var side := _recoil_side()
		_fire_from_view(muzzle, false, side)
		# Use the same side for the visible kick and the offset carried into the next shot.
		var kick := Vector2(AIM_KICK.x * side, AIM_KICK.y)
		motion.aim_recoil = (motion.aim_recoil + kick).clamp(Vector2(-AIM_KICK_LIMIT.x, 0.0), AIM_KICK_LIMIT)
		_aim_hold = AIM_HOLD_TIME


func _recoil_side() -> float:
	var side := -1.0 if _aim_recoil_random.randf() < 0.5 else 1.0
	if absf(motion.aim_recoil.x) >= AIM_YAW_RETURN_THRESHOLD:
		side = -signf(motion.aim_recoil.x)
	return side * _aim_recoil_random.randf_range(0.70, 1.0)


func _on_cases_released(spent: int) -> void:
	if not is_active():
		return
	var case_poses: Array[Transform3D] = []
	for index: int in CartoonRevolver.CAPACITY:
		var bit := 1 << index
		if spent & bit:
			var source := revolver.cartridge(index, false)
			var attachment := source.get_parent() as BoneAttachment3D
			attachment.on_skeleton_update()
			case_poses.append(source.global_transform)
	var level := _presentation_parent()
	var inherited := _owner.velocity
	for body: RigidBody3D in spawn_ejected_cases(level, revolver, _owner, spent, case_poses, inherited):
		var id := body.get_instance_id()
		_active_casings.append(id)
		body.tree_exited.connect(_forget_case.bind(id))
	if level is NetworkWorld:
		level.broadcast_revolver_cases(_owner.owner_peer_id, spent, case_poses, inherited)


func _forget_case(id: int) -> void:
	_active_casings.erase(id)


static func spawn_ejected_cases(level: Node, model: CartoonRevolver, owner: PhysicsBody3D, spent: int,
		poses: Array[Transform3D], inherited: Vector3) -> Array[RigidBody3D]:
	var parent := level.get_node_or_null("Props")
	if parent == null:
		parent = level
	var material := PhysicsMaterial.new()
	material.bounce = 0.24
	material.friction = 0.68
	var bodies: Array[RigidBody3D] = []
	for index: int in CartoonRevolver.CAPACITY:
		var bit := 1 << index
		if (spent & bit) == 0:
			continue
		var round_mesh := model.cartridge(index, false).mesh
		var bounds := round_mesh.get_aabb()
		var pose := poses[bodies.size()]
		var model_scale := pose.basis.x.length()
		var body := RigidBody3D.new()
		body.name = "RevolverSpentCase"
		body.collision_layer = 0
		body.collision_mask = 1 | CarryableLoot.PHYSICS_LAYER
		body.mass = 0.012
		body.continuous_cd = true
		body.physics_material_override = material
		var visual := MeshInstance3D.new()
		visual.mesh = round_mesh
		visual.scale = Vector3.ONE * model_scale
		visual.position = -bounds.get_center() * model_scale
		body.add_child(visual)
		var collision := CollisionShape3D.new()
		var shell := CylinderShape3D.new()
		# Small cases need clearance for the physics contact tolerance at rest.
		shell.radius = maxf(bounds.size.x, bounds.size.y) * model_scale * 0.5 + CASE_FLOOR_PADDING
		shell.height = bounds.size.z * model_scale + CASE_FLOOR_PADDING * 2.0
		collision.shape = shell
		collision.rotation.x = PI * 0.5
		body.add_child(collision)
		parent.add_child(body, true)
		body.add_collision_exception_with(owner)
		body.global_transform = Transform3D(pose.basis.orthonormalized(), pose * bounds.get_center())
		body.linear_velocity = inherited + pose.basis.z.normalized() * 0.6 + Vector3.DOWN * (0.75 + index * 0.045)
		body.angular_velocity = pose.basis.x.normalized() * (6.0 + index * 1.4)
		bodies.append(body)
		var cleanup := body.create_tween()
		cleanup.tween_interval(CASE_FLOOR_LIFETIME)
		cleanup.tween_callback(body.queue_free)
	return bodies
