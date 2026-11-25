class_name PistolWeapon
extends Node3D

signal ammo_changed(ammo: int, magazine_size: int)
signal hit_confirmed(body_part: String)
signal shot_fired(origin: Vector3)

enum Kind { PISTOL, AR15, REVOLVER }

class TravelState extends RefCounted:
	var kind: Kind
	var ammo: int
	var alternate_fire: bool
	var chamber_mask: int = 0
	var spent_chamber_mask: int = 0
	var cylinder_index: int = 0

	func _init(weapon_kind: Kind, rounds: int, fire_mode: bool) -> void:
		kind = weapon_kind
		ammo = rounds
		alternate_fire = fire_mode

class SurfaceImpact extends RefCounted:
	var collider: CollisionObject3D
	var shape_owner: int
	var visual: MeshInstance3D
	var mesh: Mesh
	var local_transform: Transform3D

@onready var motion: WeaponMotionController = $Recoil
@onready var _grips: Node3D = get_node(grip_root) as Node3D
@onready var pistol: CartoonPistol = _grips.get_node_or_null("CartoonPistol") as CartoonPistol
@onready var iron_sight: Marker3D = _grips.get_node("IronSight") as Marker3D
@onready var right_hand_grip: Marker3D = _grips.get_node("RightHandGrip") as Marker3D
@onready var left_hand_grip: Marker3D = _grips.get_node("LeftHandGrip") as Marker3D
@onready var shot_audio: AudioStreamPlayer3D = $ShotAudio
@onready var _burst_shot_audio := get_node_or_null("BurstShotAudio") as AudioStreamPlayer3D
@onready var cocking_audio: AudioStreamPlayer3D = $CockingAudio
@onready var loading_audio: AudioStreamPlayer3D = $LoadingAudio

@export var displayed_on_stand: bool = false
@export var kind: Kind = Kind.PISTOL
@export var display_name: String = "Pistol"
@export var grip_root: NodePath = NodePath(".")
@export var shot_audio_start: float = 0.0

var _owner: CharacterBody3D
var _active: bool = false
var _grip_attachment: BoneAttachment3D
var _reload_skeleton: Skeleton3D
var _magazine_bone: int = -1
var _magazine_mesh: MeshInstance3D
var _magazine_mesh_rest: Transform3D
var _magazine_handoff := ReloadHandoff.new()
var _magazine_shift := Vector3.ZERO
var _remote_reload_time := -1.0
var _impact_pool: Array[MeshInstance3D] = []
var _surface_impacts: Dictionary[MeshInstance3D, SurfaceImpact] = {}
var _impact_index: int = 0
var _active_casings: Array[int] = []
var _tracer_pool: Array[MeshInstance3D] = []
var _tracer_index: int = 0
var _tracer_mesh: SphereMesh
var _impact_mesh: SphereMesh
var _impact_material: StandardMaterial3D
var _casing_mesh: CylinderMesh
var _casing_material: StandardMaterial3D
var _casing_shape: CylinderShape3D
var _burst_recoil_hold := 0.0

const EFFECT_COLLISION_MASK := 3 | CarryableLoot.PHYSICS_LAYER
const GLASS_TRACE_STEP := 0.001
const REGION_DAMAGE: Dictionary[String, float] = {
	"head": 100.0,
	"neck": 70.0,
	"upper_torso": 27.0,
	"lower_torso": 20.0,
}
const MAX_ACTIVE_CASINGS := 8
const TRACER_POOL_SIZE := 8
const IMPACT_MARK_POOL_SIZE := 24
const ImpactSurface := preload("res://scripts/presentation/bullet_impact_surface.gd")
const IMPACT_RADIUS := 0.018
const BULLET_TRAVEL_TIME := 0.045
const CASING_LIFETIME := 12.0
const RIFLE_MUZZLE_TO_CHAMBER := 0.57
const MAGAZINE_GRIP_PITCH := deg_to_rad(10.0)
const ReloadHandoff := preload("res://scripts/presentation/reload_handoff.gd")
const BURST_KICK_MULTIPLIER := 1.75
const BURST_RECOIL_STEP := Vector2(-0.0035, 0.028)
const BURST_RECOIL_LIMIT := BURST_RECOIL_STEP * CartoonPistol.BURST_ROUNDS
const BURST_RECOIL_HOLD := 0.14
const BURST_RECOIL_RECOVERY := 0.65


func _ready() -> void:
	if shot_audio != null:
		shot_audio.bus = &"SFX"
	if cocking_audio != null:
		cocking_audio.bus = &"SFX"
	if loading_audio != null:
		loading_audio.bus = &"SFX"
	motion.sight_pivot = motion.to_local(iron_sight.global_position)
	if pistol != null:
		_reload_skeleton = pistol.find_child("Skeleton3D", true, false) as Skeleton3D
		if _reload_skeleton != null:
			_magazine_bone = _reload_skeleton.find_bone("Magazine")
			_magazine_mesh = pistol.find_child("PistolMagazine", true, false) as MeshInstance3D
			_magazine_mesh_rest = _magazine_mesh.transform
		# Keep the hand targets attached to the authored reload frame.
		var frame := pistol.find_child("PistolFrame", true, false) as Node3D
		if frame != null:
			right_hand_grip.reparent(frame, false)
			left_hand_grip.reparent(frame, false)
			_grip_attachment = frame.get_parent() as BoneAttachment3D
		# Use the authored slide cycle and spawn one world-space casing at its eject event.
		var animated_casing := pistol.find_child("ShellCasing", true, false) as MeshInstance3D
		if animated_casing != null:
			animated_casing.hide()
		pistol.fired.connect(_on_pistol_shot)
		pistol.shell_ejected.connect(_on_shell_ejected)
		pistol.ammo_changed.connect(ammo_changed.emit)
	cocking_audio.finished.connect(_on_cocking_finished)
	if multiplayer.is_server():
		call_deferred("_setup_presentation_resources")
	visible = displayed_on_stand


func activate(actor: CharacterBody3D) -> void:
	_owner = actor
	_active = true
	visible = true
	if pistol != null:
		pistol.ammo = pistol.magazine_size


func deactivate() -> void:
	_active = false
	_owner = null
	motion.reset()
	_burst_recoil_hold = 0.0
	if pistol != null:
		pistol.reset_state()
	_remote_reload_time = -1.0
	if _magazine_mesh != null:
		sync_hand_grips()
	shot_audio.stop()
	if _burst_shot_audio != null:
		_burst_shot_audio.stop()
	cocking_audio.stop()
	loading_audio.stop()


func is_active() -> bool:
	return _active and is_instance_valid(_owner)


func is_firing_or_reloading() -> bool:
	return pistol.is_firing() or pistol.is_reloading()


func capture_travel_state() -> TravelState:
	return TravelState.new(kind, pistol.ammo, pistol.burst_enabled)


func restore_travel_state(state: TravelState) -> void:
	pistol.ammo = clampi(state.ammo, 0, pistol.magazine_size)
	pistol.burst_enabled = state.alternate_fire
	pistol.ammo_changed.emit(pistol.ammo, pistol.magazine_size)


func clear_round_effects() -> void:
	for mark: MeshInstance3D in _impact_pool:
		if is_instance_valid(mark):
			mark.queue_free()
	for tracer: MeshInstance3D in _tracer_pool:
		if is_instance_valid(tracer):
			tracer.queue_free()
	for casing_id: int in _active_casings.duplicate():
		_remove_casing(casing_id)
	_impact_pool.clear()
	_surface_impacts.clear()
	_tracer_pool.clear()


func sync_hand_grips(pocket: Vector3 = Vector3.INF) -> void:
	# IK samples the current animation before the deferred attachment update.
	if _grip_attachment != null:
		_grip_attachment.on_skeleton_update()
	if _magazine_mesh == null:
		return
	var time := get_magazine_reload_time()
	_magazine_shift = Vector3.ZERO
	if pocket.is_finite() and time >= 0.0:
		_magazine_shift = (pocket - _nominal_magazine_wrist().origin) * ReloadHandoff.reach(time, ReloadHandoff.PISTOL)
		var attachment := _magazine_mesh.get_parent() as BoneAttachment3D
		if attachment != null:
			attachment.on_skeleton_update()
	_magazine_handoff.present(_magazine_mesh, pistol, _magazine_mesh_rest,
		pistol.global_basis.inverse() * _magazine_shift, time, ReloadHandoff.PISTOL)


func get_right_hand_target() -> Transform3D:
	return right_hand_grip.global_transform.orthonormalized()


func get_left_hand_target() -> Transform3D:
	var grip := left_hand_grip.global_transform.orthonormalized()
	var reload_weight := get_reload_hand_weight()
	if reload_weight > 0.0:
		# Reach around the frame on the way to the magazine and back to the grip.
		grip = grip.interpolate_with(get_reload_hand_target(), reload_weight)
		var clearance := 0.046 if kind == Kind.AR15 else 0.032
		grip.origin -= _grips.global_basis.x.normalized() * (4.0 * clearance * reload_weight * (1.0 - reload_weight))
	return grip


func get_reload_hand_weight() -> float:
	return magazine_hand_weight(get_magazine_reload_time()) if _magazine_bone >= 0 else 0.0


func get_magazine_reload_time() -> float:
	return pistol.anim.current_animation_position if pistol != null and pistol.is_reloading() else _remote_reload_time


func sample_remote_reload(time: float) -> void:
	if _remote_reload_time < 0.0 and time < 0.0:
		return
	_remote_reload_time = time
	if pistol != null:
		pistol.sample_pose(&"Reload" if time >= 0.0 else &"Idle", maxf(0.0, time))


static func magazine_hand_weight(time: float) -> float:
	return smoothstep(0.0, 0.10, time) * (1.0 - smoothstep(0.80, 1.15, time))


func get_reload_hand_target() -> Transform3D:
	var wrist := _nominal_magazine_wrist()
	wrist.origin += _magazine_shift
	return wrist


func _nominal_magazine_wrist() -> Transform3D:
	var support := left_hand_grip.global_transform.orthonormalized()
	if _reload_skeleton == null or _magazine_bone < 0:
		return support
	# Read the current bone pose directly: attachments update later in the frame.
	# Ignore the magazine's hide/show scale during the swap.
	var magazine := _reload_skeleton.global_transform * _reload_skeleton.get_bone_global_pose(_magazine_bone)
	var frame_basis := right_hand_grip.get_parent_node_3d().global_basis.orthonormalized()
	support.basis = Basis(frame_basis.x, MAGAZINE_GRIP_PITCH) * support.basis
	support.origin = magazine.origin + frame_basis * Vector3(-0.036, -0.037, 0.015)
	return support


func pull_trigger() -> void:
	if is_active():
		pistol.pull_trigger()


func release_trigger() -> void:
	if is_active():
		pistol.release_trigger()


func cancel_trigger() -> void:
	if pistol != null:
		pistol.cancel_burst()
		_burst_recoil_hold = 0.0
		motion.aim_recoil = Vector2.ZERO
	else:
		release_trigger()


func reload() -> void:
	if is_active():
		pistol.reload()
		if pistol.is_reloading():
			_play_cocking()


func toggle_fire_mode() -> String:
	pistol.burst_enabled = not pistol.burst_enabled
	_play_cocking()
	return "BURST" if pistol.burst_enabled else "SEMI"


func _process(delta: float) -> void:
	for mark: MeshInstance3D in _surface_impacts.keys():
		var impact := _surface_impacts[mark]
		if not is_instance_valid(impact.collider) or not impact.collider.is_inside_tree() \
				or not impact.collider.get_shape_owners().has(impact.shape_owner) \
				or impact.collider.is_shape_owner_disabled(impact.shape_owner) \
				or not is_instance_valid(impact.visual) or not ImpactSurface.is_drawn(impact.visual) \
				or impact.visual.mesh != impact.mesh:
			mark.hide()
			_surface_impacts.erase(mark)
			continue
		mark.global_transform = impact.visual.global_transform * impact.local_transform
	if pistol == null or motion.aim_recoil.is_zero_approx():
		return
	_burst_recoil_hold = maxf(0.0, _burst_recoil_hold - delta)
	if _burst_recoil_hold == 0.0:
		motion.aim_recoil = motion.aim_recoil.move_toward(Vector2.ZERO, BURST_RECOIL_RECOVERY * delta)


func get_ballistic_transform(visible_muzzle: Transform3D) -> Transform3D:
	return global_transform * motion.global_transform.affine_inverse() * visible_muzzle


func _on_pistol_shot(visible_muzzle: Transform3D) -> void:
	if not is_active():
		return
	var burst_round := pistol.anim.current_animation == &"ShootRapid"
	_fire_from_view(visible_muzzle, burst_round)
	if burst_round:
		# Carry some of the kick into the aim for the next round.
		motion.aim_recoil = (motion.aim_recoil + BURST_RECOIL_STEP).clamp(
			Vector2(BURST_RECOIL_LIMIT.x, 0.0), Vector2(0.0, BURST_RECOIL_LIMIT.y))
		_burst_recoil_hold = BURST_RECOIL_HOLD


func _fire_from_view(visible_muzzle: Transform3D, burst_round: bool = false) -> void:
	var camera := _owner.get_node_or_null("Camera3D") as Camera3D
	var eye := camera.global_position if camera != null else Vector3.INF
	var aim := Vector3.ZERO
	if camera != null and camera.is_ancestor_of(self):
		aim = -(camera.global_basis * motion.get_aim_recoil_basis()).z.normalized()
	_on_fired(get_ballistic_transform(visible_muzzle), visible_muzzle.origin, eye, aim, burst_round)


func _get_bore_start(muzzle: Vector3, direction: Vector3, eye: Vector3) -> Vector3:
	# Trace along the bore back to eye depth to catch surfaces the muzzle has passed through.
	var eye_depth := (muzzle - eye).dot(direction) if eye.is_finite() else 0.0
	var chamber_depth := RIFLE_MUZZLE_TO_CHAMBER if kind == Kind.AR15 else 0.0
	return muzzle - direction * maxf(eye_depth, chamber_depth)


func _on_fired(
	muzzle_transform: Transform3D, visual_origin: Vector3 = Vector3.INF, eye: Vector3 = Vector3.INF,
	view_aim: Vector3 = Vector3.ZERO, burst_round: bool = false
) -> void:
	if not is_active():
		return
	var sound := _burst_shot_audio if burst_round and _burst_shot_audio != null else shot_audio
	sound.play(shot_audio_start)
	motion.add_recoil(BURST_KICK_MULTIPLIER if burst_round else 1.0)
	var world := get_world_3d()
	if world == null:
		return
	shot_fired.emit(muzzle_transform.origin)
	var muzzle := muzzle_transform.origin
	var bore := -muzzle_transform.basis.z.normalized()
	var bore_start := _get_bore_start(muzzle, bore, eye)
	var view_shot := not view_aim.is_zero_approx()
	var direction := view_aim if view_shot else bore
	var start := eye if view_shot else bore_start
	var ray_end := start + direction * 100.0

	var hitbox_ray := PhysicsRayQueryParameters3D.create(start, ray_end, 2)
	hitbox_ray.collide_with_areas = true
	hitbox_ray.collide_with_bodies = false
	var exclusions: Array[RID] = []
	for area: Node in _owner.find_children("*", "Area3D", true, false):
		exclusions.append((area as Area3D).get_rid())
	var surface_hit: Dictionary = {}
	for controller: Node in get_tree().get_nodes_in_group("humanoid_hit_surfaces"):
		if (controller as Node3D).get_world_3d() != world:
			continue
		# Mesh-surface tests bypass PhysicsRayQueryParameters3D.exclude.
		# Apply the shooter exclusion here too, including nested view/body rigs.
		if _owner.is_ancestor_of(controller) or _damage_target(controller) == _owner:
			continue
		for area: DamageHitbox in controller._hitboxes:
			exclusions.append(area.get_rid())
		var candidate: Dictionary = controller.intersect_shot(start, ray_end)
		if not candidate.is_empty() and (surface_hit.is_empty() or start.distance_squared_to(candidate.position) < start.distance_squared_to(surface_hit.position)):
			surface_hit = candidate
	hitbox_ray.exclude = exclusions
	var hitbox_hit := world.direct_space_state.intersect_ray(hitbox_ray)
	if not surface_hit.is_empty() and (hitbox_hit.is_empty() or start.distance_squared_to(surface_hit.position) < start.distance_squared_to(hitbox_hit.position)):
		hitbox_hit = surface_hit
	var hitbox := hitbox_hit.get("collider") as DamageHitbox
	var target := _damage_target(hitbox)
	if target == _owner:
		# Never register impacts, wounds or damage on the weapon's owner.
		hitbox = null
		target = null

	var world_ray := PhysicsRayQueryParameters3D.create(start, ray_end, EFFECT_COLLISION_MASK, [_owner.get_rid()])
	var glass_hits: Array[Dictionary] = []
	var world_hit := _trace_cover(world_ray, glass_hits)
	if view_shot:
		var depth := direction.dot((hitbox_hit.get("position", ray_end) as Vector3) - eye)
		var obstruction := _trace_muzzle_cover(eye, bore_start, muzzle, direction, depth, glass_hits)
		if not obstruction.is_empty() and (world_hit.is_empty() or
				direction.dot((obstruction.position as Vector3) - eye) < direction.dot((world_hit.position as Vector3) - eye)):
			world_hit = obstruction
			hitbox = null

	var endpoint := world_hit.get("position", ray_end) as Vector3
	var hits_character := hitbox != null and start.distance_squared_to(hitbox_hit["position"]) <= start.distance_squared_to(endpoint)
	if hits_character:
		endpoint = hitbox_hit["position"] as Vector3
	for impact: Dictionary in glass_hits:
		if ((impact.position as Vector3) - endpoint).dot(direction) <= GLASS_TRACE_STEP:
			if impact.has("vehicle_pane"):
				(impact.collider as StreetCar).damage.break_pane(impact.vehicle_pane)
			else:
				(impact.collider as CollisionObject3D).break_glass()
	if hits_character:
		var normal := hitbox_hit["normal"] as Vector3
		_spawn_character_impact_mark(endpoint, normal, hitbox, hitbox_hit)
		hitbox.register_hit(endpoint, normal)
		if target != null:
			var ragdoll := target.get_node_or_null("Ragdoll") as HumanoidRagdoll
			if ragdoll != null and ragdoll.is_active():
				ragdoll.apply_shot_impulse.call_deferred(hitbox.bone_index, direction)
			target.call("apply_weapon_damage", _damage_for_hitbox(hitbox), hitbox.body_part)
		hit_confirmed.emit(hitbox.body_part)
	elif not world_hit.is_empty():
		var collider := world_hit["collider"] as CollisionObject3D
		if collider is StreetCar:
			collider.damage.take_damage(10.0 if kind == Kind.PISTOL else 15.0)
			_spawn_impact_mark(world_hit, collider, 0)
		else:
			var shape_index := int(world_hit["shape"])
			var visual_root := collider.get_meta(&"bullet_impact_visual_root", collider) as Node
			var impact_direction: Vector3 = world_hit["ray_direction"]
			# Some loot proxies are sunk into the floor or cover only the base.
			var look_back := 0.25 if collider is CarryableLoot else 0.06
			var mark_hit := ImpactSurface.intersect(visual_root, endpoint - impact_direction * look_back,
				endpoint + impact_direction * 0.12)
			if not mark_hit.is_empty():
				_spawn_impact_mark(mark_hit, collider, shape_index)

	if not burst_round and (endpoint - muzzle).dot(direction) > 0.0:
		_spawn_bullet_tracer(visual_origin if visual_origin.is_finite() else muzzle, endpoint)


func _damage_for_hitbox(hitbox: DamageHitbox) -> float:
	return REGION_DAMAGE.get(hitbox.body_part, 20.0 * hitbox.get_damage_multiplier())


func _trace_muzzle_cover(
	eye: Vector3, bore_start: Vector3, muzzle: Vector3, aim: Vector3, target_depth: float,
	glass_hits: Array[Dictionary]
) -> Dictionary:
	# The sight ray handles targets closer than the muzzle. Check the actual
	# barrel only up to the target depth, so cover behind a target cannot block it.
	var barrel := muzzle - bore_start
	var barrel_depth := barrel.dot(aim)
	var length := clampf((target_depth - (bore_start - eye).dot(aim)) / maxf(barrel_depth, 0.001), 0.0, 1.0)
	var query := PhysicsRayQueryParameters3D.create(eye, bore_start, EFFECT_COLLISION_MASK, [_owner.get_rid()])
	var cover := _trace_cover(query, glass_hits) if not eye.is_equal_approx(bore_start) else {}
	if cover.is_empty() and length > 0.0:
		query.from = bore_start
		query.to = bore_start + barrel * length
		cover = _trace_cover(query, glass_hits)
	return cover


func _damage_target(node: Node) -> Node:
	while node != null:
		if node.has_method("apply_weapon_damage"):
			return node
		node = node.get_parent()
	return null


func _trace_cover(ray: PhysicsRayQueryParameters3D, glass_hits: Array[Dictionary]) -> Dictionary:
	var world := get_world_3d()
	var space := world.direct_space_state
	var excludes := ray.exclude
	var direction := ray.from.direction_to(ray.to)
	var vehicle_hit: Dictionary = {}
	var vehicle_distance := INF
	for car: StreetCar in get_tree().get_nodes_in_group(StreetCar.VEHICLE_GROUP):
		if car.get_world_3d() != world or car.damage == null:
			continue
		var candidate := car.damage.trace(ray.from, ray.to, glass_hits)
		if candidate.is_empty():
			continue
		var distance := ray.from.distance_squared_to(candidate.position)
		if distance < vehicle_distance:
			vehicle_hit = candidate
			vehicle_distance = distance
	var origin := ray.from
	var hit := space.intersect_ray(ray)
	while not hit.is_empty():
		if not vehicle_hit.is_empty() and origin.distance_squared_to(hit.position) > vehicle_distance:
			return vehicle_hit
		var collider := hit["collider"] as CollisionObject3D
		if collider is StreetCar or _damage_target(collider) != null:
			# Vehicle panels and humanoid hit areas are queried independently of movement proxies.
			excludes.append(hit["rid"] as RID)
			ray.exclude = excludes
		elif _is_penetrable_glass(collider, hit["shape"]):
			glass_hits.append(hit)
			# Start inside the convex pane so the next ray skips that shape.
			# Keep the body in the query because its frame/base can still stop the shot.
			ray.from = (hit.position as Vector3) + direction * GLASS_TRACE_STEP
			if (ray.to - ray.from).dot(direction) <= 0.0:
				return {}
		else:
			hit["ray_direction"] = direction
			return hit
		hit = space.intersect_ray(ray)
	return vehicle_hit


func _is_penetrable_glass(collider: CollisionObject3D, shape_index: int) -> bool:
	if not (collider is AuirelBreakableWindow or collider is AuirelFrontDoorLeaf or collider is AuirelDisplayCase):
		return false
	var shape_owner := collider.shape_find_owner(shape_index)
	return collider.shape_owner_get_owner(shape_owner) == collider.get_glass_collision()


func _setup_presentation_resources() -> void:
	if not is_inside_tree():
		return
	_tracer_mesh = SphereMesh.new()
	_tracer_mesh.radius = 0.025
	_tracer_mesh.height = 0.05
	var tracer_material := StandardMaterial3D.new()
	tracer_material.albedo_color = Color(1.0, 0.78, 0.18)
	tracer_material.emission_enabled = true
	tracer_material.emission = Color(1.0, 0.45, 0.05)
	tracer_material.emission_energy_multiplier = 4.0
	_tracer_mesh.material = tracer_material
	_impact_mesh = SphereMesh.new()
	_impact_mesh.radius = 0.04
	_impact_mesh.height = 0.08
	_impact_material = StandardMaterial3D.new()
	_impact_material.albedo_color = Color(0.03, 0.02, 0.015)
	_impact_material.roughness = 1.0
	_impact_mesh.material = _impact_material
	var rifle := kind == Kind.AR15
	var casing_radius := 0.006 if rifle else 0.0055
	var casing_length := 0.043 if rifle else 0.020
	_casing_mesh = CylinderMesh.new()
	_casing_mesh.top_radius = casing_radius
	_casing_mesh.bottom_radius = casing_radius
	_casing_mesh.height = casing_length
	_casing_material = StandardMaterial3D.new()
	_casing_material.albedo_color = Color(0.72, 0.42, 0.08)
	_casing_material.metallic = 0.7
	_casing_material.roughness = 0.3
	_casing_mesh.material = _casing_material
	_casing_shape = CylinderShape3D.new()
	_casing_shape.radius = casing_radius
	_casing_shape.height = casing_length
	for _index in TRACER_POOL_SIZE:
		var tracer := MeshInstance3D.new()
		tracer.mesh = _tracer_mesh
		tracer.visible = false
		_presentation_parent().add_child(tracer)
		_tracer_pool.append(tracer)
	for _index in IMPACT_MARK_POOL_SIZE:
		var mark := MeshInstance3D.new()
		mark.mesh = _impact_mesh
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.visible = false
		_presentation_parent().add_child(mark)
		_impact_pool.append(mark)


func _spawn_bullet_tracer(start: Vector3, endpoint: Vector3) -> void:
	if _tracer_pool.is_empty():
		return
	var tracer := _tracer_pool[_tracer_index]
	_tracer_index = (_tracer_index + 1) % _tracer_pool.size()
	tracer.visible = true
	tracer.global_position = start
	var tween := create_tween()
	tween.tween_property(tracer, "global_position", endpoint, BULLET_TRAVEL_TIME)
	tween.tween_callback(_hide_tracer.bind(tracer))


func _hide_tracer(tracer: MeshInstance3D) -> void:
	if is_instance_valid(tracer):
		tracer.visible = false


func _spawn_character_impact_mark(impact_position: Vector3, normal: Vector3, hitbox: DamageHitbox,
		surface_hit: Dictionary) -> void:
	var controller := hitbox.get_parent() as HumanoidHitboxController
	if controller != null:
		controller.spawn_injury_effect(impact_position, normal, hitbox, surface_hit)
		return
	if _impact_pool.is_empty():
		return
	var mark := _impact_pool[_impact_index]
	_impact_index = (_impact_index + 1) % _impact_pool.size()
	_surface_impacts.erase(mark)
	mark.visible = true
	hitbox.attach_impact_mark(mark, impact_position, normal)


func _spawn_impact_mark(hit: Dictionary, collider: CollisionObject3D, shape_index: int) -> void:
	if _impact_pool.is_empty():
		return
	var normal: Vector3 = hit.normal
	var up := Vector3.RIGHT if absf(normal.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var tangent := Basis.looking_at(normal, up)
	var radius := ImpactSurface.supported_radius(hit, tangent, IMPACT_RADIUS)
	if radius <= 0.0:
		return
	var mark := _impact_pool[_impact_index]
	_impact_index = (_impact_index + 1) % _impact_pool.size()
	if mark.get_parent() != _presentation_parent():
		mark.reparent(_presentation_parent(), false)
	mark.visible = true
	mark.global_position = (hit.position as Vector3) + normal * 0.0015
	var scale_ratio := radius / _impact_mesh.radius
	mark.global_basis = tangent.scaled_local(Vector3(scale_ratio, scale_ratio, 0.025))
	var impact := SurfaceImpact.new()
	impact.collider = collider
	impact.shape_owner = collider.shape_find_owner(shape_index)
	impact.visual = hit.mesh
	impact.mesh = impact.visual.mesh
	impact.local_transform = impact.visual.global_transform.affine_inverse() * mark.global_transform
	_surface_impacts[mark] = impact


func _on_shell_ejected(eject_transform: Transform3D) -> void:
	if not is_active() or _casing_mesh == null:
		return
	if _active_casings.size() >= MAX_ACTIVE_CASINGS:
		_remove_casing(_active_casings[0])
	var casing := RigidBody3D.new()
	var rifle := kind == Kind.AR15
	casing.name = "AR15ShellCasing" if rifle else "PistolShellCasing"
	casing.collision_layer = 0
	casing.mass = 0.008 if rifle else 0.005
	casing.continuous_cd = true
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _casing_mesh
	casing.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	collision.shape = _casing_shape
	casing.add_child(collision)
	_presentation_parent().add_child(casing)
	casing.add_collision_exception_with(_owner)
	casing.global_transform = eject_transform.orthonormalized()
	var eject_basis := casing.global_basis
	casing.linear_velocity = eject_basis.x * 2.4 + Vector3.UP * 1.05 - global_basis.z * 0.25
	casing.angular_velocity = eject_basis.x * 8.0 + eject_basis.z * 14.0
	var casing_id := casing.get_instance_id()
	_active_casings.append(casing_id)
	get_tree().create_timer(CASING_LIFETIME).timeout.connect(_remove_casing.bind(casing_id))


func _remove_casing(casing_id: int) -> void:
	_active_casings.erase(casing_id)
	var casing := instance_from_id(casing_id) as RigidBody3D
	if casing != null:
		casing.queue_free()


func _presentation_parent() -> Node:
	var current_scene := get_tree().current_scene
	return current_scene if current_scene != null else get_tree().root


func _on_cocking_finished() -> void:
	if is_active() and pistol != null and pistol.is_reloading():
		loading_audio.play()


func _play_cocking() -> void:
	if is_active():
		cocking_audio.play()
