class_name PistolWeapon
extends Node3D

signal ammo_changed(ammo: int, magazine_size: int)
signal hit_confirmed(body_part: String)
signal shot_fired(origin: Vector3)
# Weapons with a stow animation emit this when the animation completes.
@warning_ignore("unused_signal")
signal stowed

enum Kind { PISTOL, AR15, M1911, HK416, DESERT_EAGLE, VECTOR, MP5, REMINGTON_870, AA12, SCAR_L, AK103, REVOLVER }

const PRIMARY_ORDER: Array[Kind] = [Kind.AR15, Kind.HK416, Kind.SCAR_L, Kind.AK103, Kind.VECTOR, Kind.MP5, Kind.REMINGTON_870, Kind.AA12]
const SIDEARM_ORDER: Array[Kind] = [Kind.PISTOL, Kind.M1911, Kind.DESERT_EAGLE, Kind.REVOLVER]

const DAMAGE_RULES: DamageCalculator = preload("res://assets/weapons/profiles/damage_rules.tres")

class TravelState extends RefCounted:
	var kind: Kind
	var ammo: int
	var automatic: bool
	var module_mask := -1
	var alternate_fire: bool:
		get:
			return automatic
		set(value):
			automatic = value
	var chamber_mask: int = 0
	var spent_chamber_mask: int = 0
	var cylinder_index: int = 0

	func _init(weapon_kind: Kind, rounds: int, fire_mode: bool) -> void:
		kind = weapon_kind
		ammo = rounds
		automatic = fire_mode

class SurfaceImpact extends RefCounted:
	var collider: CollisionObject3D
	var shape_owner: int
	var visual: MeshInstance3D
	var mesh: Mesh
	var local_transform: Transform3D

@onready var motion: WeaponMotionController = $Recoil
@onready var _grips: Node3D = get_node(grip_root) as Node3D
@onready var pistol: PistolAction = _grips.get_node_or_null(action_path) as PistolAction
@onready var iron_sight: Marker3D = _grips.get_node("IronSight") as Marker3D
@onready var right_hand_grip: Marker3D = _grips.get_node("RightHandGrip") as Marker3D
@onready var left_hand_grip: Marker3D = _grips.get_node("LeftHandGrip") as Marker3D
@onready var shot_audio: AudioStreamPlayer3D = $ShotAudio
@onready var cocking_audio: AudioStreamPlayer3D = $CockingAudio
@onready var loading_audio: AudioStreamPlayer3D = $LoadingAudio

@export var profile: WeaponProfile = preload("res://assets/weapons/profiles/pistol.tres")
@export var action_path: NodePath = ^"Beretta92FS"
@export var displayed_on_stand: bool = false
@export var kind: Kind = Kind.PISTOL
@export var display_name: String = "Beretta 92FS"
@export var grip_root: NodePath = NodePath(".")
@export_range(1.0, 200.0) var shot_range: float = 100.0
@export var shot_audio_start: float = 0.0

var _owner: CharacterBody3D
var _active: bool = false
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
const SUPPRESSED_NOISE_SCALE := 0.4


static func is_rifle(weapon_kind: Kind) -> bool:
	return weapon_kind in [Kind.AR15, Kind.HK416, Kind.SCAR_L, Kind.AK103]


static func uses_long_gun_pose(weapon_kind: Kind) -> bool:
	return is_rifle(weapon_kind) or is_smg(weapon_kind) or is_shotgun(weapon_kind)


static func is_shotgun(weapon_kind: Kind) -> bool:
	return weapon_kind == Kind.REMINGTON_870 or weapon_kind == Kind.AA12


static func is_smg(weapon_kind: Kind) -> bool:
	return weapon_kind == Kind.VECTOR or weapon_kind == Kind.MP5


func _ready() -> void:
	if shot_audio != null:
		shot_audio.bus = &"SFX"
	if cocking_audio != null:
		cocking_audio.bus = &"SFX"
	if loading_audio != null:
		loading_audio.bus = &"SFX"
	motion.sight_pivot = motion.to_local(iron_sight.global_position)
	if pistol != null:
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
	if pistol != null:
		pistol.reset_state()
	_remote_reload_time = -1.0
	shot_audio.stop()
	cocking_audio.stop()
	loading_audio.stop()


func is_active() -> bool:
	return _active and is_instance_valid(_owner)


func has_animated_stow() -> bool:
	return false


func begin_stow() -> void:
	pass


func resume_from_stow() -> void:
	pass


func can_enter_ads() -> bool:
	return true


func capture_travel_state() -> TravelState:
	var state := TravelState.new(kind, pistol.ammo, false)
	if get_available_modules() != 0:
		state.module_mask = get_module_mask()
	return state
func is_firing_or_reloading() -> bool:
	return pistol != null and (pistol.is_firing() or pistol.is_reloading())


func restore_travel_state(state: TravelState) -> void:
	if state.module_mask >= 0:
		set_modules(state.module_mask)
	pistol.ammo = clampi(state.ammo, 0, pistol.magazine_size)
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


func get_reload_hand_weight() -> float:
	return 0.0


func get_reload_hand_target() -> Transform3D:
	return left_hand_grip.global_transform.orthonormalized()


func get_reload_view_lift() -> float:
	return 0.14


func get_view_action_pose() -> Transform3D:
	return Transform3D.IDENTITY



func sync_hand_grips(_pocket: Vector3 = Vector3.INF) -> void:
	pass


func get_right_hand_target() -> Transform3D:
	return right_hand_grip.global_transform.orthonormalized()


func get_left_hand_target() -> Transform3D:
	return left_hand_grip.global_transform.orthonormalized()


func get_magazine_reload_time() -> float:
	return pistol.anim.current_animation_position if pistol != null and pistol.is_reloading() else _remote_reload_time


func sample_remote_reload(time: float) -> void:
	_remote_reload_time = time


func pull_trigger() -> void:
	if is_active():
		pistol.fire()


func release_trigger() -> void:
	# Sidearms fire one shot on press. Rifles override this to end held fire.
	pass


func cancel_trigger() -> void:
	release_trigger()


func reload() -> void:
	if is_active():
		pistol.reload()
		if pistol.is_reloading():
			_play_cocking()


func toggle_fire_mode() -> String:
	return ""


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


func get_ballistic_transform(visible_muzzle: Transform3D) -> Transform3D:
	return global_transform * motion.global_transform.affine_inverse() * visible_muzzle


func get_shot_noise_scale() -> float:
	return 1.0


func get_available_modules() -> int:
	return 0


func get_module_mask() -> int:
	return 0


func set_modules(_mask: int) -> void:
	pass


func get_ads_sight() -> Marker3D:
	return iron_sight


func get_view_muzzle() -> Node3D:
	return find_child("Muzzle", true, false) as Node3D


func get_reflex_sight() -> ReflexSight:
	return null


func update_view_sight(camera: Camera3D, obscured: bool) -> void:
	var reflex := get_reflex_sight()
	if reflex != null:
		reflex.project_shot_direction(Vector3.ZERO if obscured else _get_view_shot_direction(camera))


func get_magnified_sight() -> MagnifiedSight:
	return null


func get_ads_entry_time_scale() -> float:
	return 1.0


func _on_pistol_shot(visible_muzzle: Transform3D) -> void:
	if is_active():
		_fire_from_view(visible_muzzle)


func _fire_from_view(visible_muzzle: Transform3D) -> void:
	var camera := _owner.get_node_or_null("Camera3D") as Camera3D
	var eye := camera.global_position if camera != null else Vector3.INF
	var aim := Vector3.ZERO
	if camera != null and camera.is_ancestor_of(self):
		aim = _get_view_shot_direction(camera)
	_on_fired(get_ballistic_transform(visible_muzzle), visible_muzzle.origin, eye, aim)


func _get_view_shot_direction(camera: Camera3D) -> Vector3:
	return -(camera.global_basis * motion.get_aim_recoil_basis()).z.normalized()


func _get_bore_start(muzzle: Vector3, direction: Vector3, eye: Vector3) -> Vector3:
	# Trace along the bore back to eye depth to catch surfaces the muzzle has passed through.
	var eye_depth := (muzzle - eye).dot(direction) if eye.is_finite() else 0.0
	var chamber_depth := RIFLE_MUZZLE_TO_CHAMBER if is_rifle(kind) else 0.0
	return muzzle - direction * maxf(eye_depth, chamber_depth)


func _on_fired(
	muzzle_transform: Transform3D, visual_origin: Vector3 = Vector3.INF, eye: Vector3 = Vector3.INF,
	view_aim: Vector3 = Vector3.ZERO
) -> void:
	if not is_active() or not multiplayer.is_server():
		return
	var sound := shot_audio
	sound.play(shot_audio_start)
	motion.add_recoil()
	var world := get_world_3d()
	if world == null:
		return
	shot_fired.emit(muzzle_transform.origin)
	var direction := -muzzle_transform.basis.z.normalized() if view_aim.is_zero_approx() else view_aim
	var hit_part := ""
	var directions := _get_shot_directions(direction)
	for index in directions.size():
		var result := _trace_shot(muzzle_transform, eye, view_aim, _owner, directions[index])
		var part := _resolve_shot(result, directions[index], muzzle_transform.origin, visual_origin, index == 0)
		if hit_part.is_empty():
			hit_part = part
	if not hit_part.is_empty():
		hit_confirmed.emit(hit_part)


func _get_shot_directions(center: Vector3) -> Array[Vector3]:
	return [center]


static func _get_pellet_directions(
	center: Vector3, pellet_count: int, spread_degrees: float, random: RandomNumberGenerator
) -> Array[Vector3]:
	var directions: Array[Vector3] = [center]
	var up := Vector3.FORWARD if absf(center.dot(Vector3.UP)) > 0.99 else Vector3.UP
	var pattern := Basis.looking_at(center, up)
	var spread := tan(deg_to_rad(spread_degrees))
	var rotation_offset := random.randf_range(0.0, TAU)
	for i in range(1, pellet_count):
		var azimuth := rotation_offset + float(i - 1) * TAU / (pellet_count - 1)
		var radius := random.randf_range(0.60, 1.0) * spread
		directions.append((center + radius * (pattern.x * cos(azimuth) + pattern.y * sin(azimuth))).normalized())
	return directions


func _resolve_shot(shot: Dictionary, direction: Vector3, muzzle: Vector3, visual_origin: Vector3, tracer: bool) -> String:
	var endpoint := shot["position"] as Vector3
	var hitbox := shot.get("collider") as DamageHitbox
	var hit_part := ""
	if hitbox != null:
		var normal := shot["normal"] as Vector3
		var hit := WeaponHit.new(profile, shot, direction, muzzle)
		_spawn_character_impact_mark(endpoint, normal, hitbox, shot, hit.covered)
		hitbox.register_hit(endpoint, normal, hit.covered)
		var target := _damage_target(hitbox)
		if target != null:
			if kind == Kind.REVOLVER:
				target.call("apply_weapon_damage", _damage_for_hitbox(hitbox), hitbox.body_part)
			else:
				DAMAGE_RULES.apply_hit(target, hit)
			var ragdoll := target.get_node_or_null("Ragdoll") as HumanoidRagdoll
			if ragdoll != null:
				ragdoll.apply_shot_impulse.call_deferred(hitbox.bone_index, direction * 2.0)
		hit_part = "vest" if hit.covered else hitbox.body_part
	elif shot.has("collider"):
		var collider := shot["collider"] as CollisionObject3D
		if collider is StreetCar:
			collider.damage.take_damage(10.0 if not uses_long_gun_pose(kind) else 15.0)
			_spawn_impact_mark(shot, collider, 0)
		else:
			var visual_root := collider.get_meta(&"bullet_impact_visual_root", collider) as Node
			var impact_direction: Vector3 = shot["ray_direction"]
			var look_back := 0.25 if collider is CarryableLoot else 0.06
			var mark_hit := ImpactSurface.intersect(visual_root, endpoint - impact_direction * look_back,
				endpoint + impact_direction * 0.12)
			if not mark_hit.is_empty():
				_spawn_impact_mark(mark_hit, collider, int(shot["shape"]))

	if tracer and (endpoint - muzzle).dot(direction) > 0.0:
		_spawn_bullet_tracer(visual_origin if visual_origin.is_finite() else muzzle, endpoint)
	return hit_part


func _trace_shot(
	muzzle_transform: Transform3D, eye: Vector3, view_aim: Vector3, shooter: CharacterBody3D,
	shot_direction: Vector3 = Vector3.ZERO
) -> Dictionary:
	var world := get_world_3d()
	var muzzle := muzzle_transform.origin
	var bore := -muzzle_transform.basis.z.normalized()
	var bore_start := _get_bore_start(muzzle, bore, eye)
	var view_shot := not view_aim.is_zero_approx()
	var direction := view_aim if view_shot else bore
	if not shot_direction.is_zero_approx():
		direction = shot_direction
	var start := eye if view_shot else bore_start
	var ray_end := start + direction * shot_range

	var hitbox_ray := PhysicsRayQueryParameters3D.create(start, ray_end, 2)
	hitbox_ray.collide_with_areas = true
	hitbox_ray.collide_with_bodies = false
	var exclusions: Array[RID] = []
	for area: Node in shooter.find_children("*", "Area3D", true, false):
		exclusions.append((area as Area3D).get_rid())
	var surface_hit: Dictionary = {}
	for controller: Node in get_tree().get_nodes_in_group("humanoid_hit_surfaces"):
		if (controller as Node3D).get_world_3d() != world:
			continue
		# Mesh-surface tests bypass PhysicsRayQueryParameters3D.exclude.
		# Apply the shooter exclusion here too, including nested view/body rigs.
		if shooter.is_ancestor_of(controller) or _damage_target(controller) == shooter:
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
	if _damage_target(hitbox) == shooter:
		# Never register impacts, wounds or damage on the weapon's owner.
		hitbox = null

	var world_ray := PhysicsRayQueryParameters3D.create(start, ray_end, EFFECT_COLLISION_MASK, [shooter.get_rid()])
	var glass_hits: Array[Dictionary] = []
	var world_hit := _trace_cover(world_ray, glass_hits)
	if view_shot:
		var depth := direction.dot((hitbox_hit.get("position", ray_end) as Vector3) - eye)
		var obstruction := _trace_muzzle_cover(eye, bore_start, muzzle, direction, depth, shooter.get_rid(), glass_hits)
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
		return hitbox_hit
	return {"position": ray_end} if world_hit.is_empty() else world_hit


func _damage_for_hitbox(hitbox: DamageHitbox) -> float:
	return REGION_DAMAGE.get(hitbox.body_part, 20.0 * hitbox.get_damage_multiplier())


func _trace_muzzle_cover(
	eye: Vector3, bore_start: Vector3, muzzle: Vector3, aim: Vector3, target_depth: float, shooter: RID,
	glass_hits: Array[Dictionary]
) -> Dictionary:
	# The sight ray handles targets closer than the muzzle. Check the actual
	# barrel only up to the target depth, so cover behind a target cannot block it.
	var barrel := muzzle - bore_start
	var barrel_depth := barrel.dot(aim)
	var length := clampf((target_depth - (bore_start - eye).dot(aim)) / maxf(barrel_depth, 0.001), 0.0, 1.0)
	var query := PhysicsRayQueryParameters3D.create(eye, bore_start, EFFECT_COLLISION_MASK, [shooter])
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
	_setup_casing_resources()
	for _index in TRACER_POOL_SIZE:
		var tracer := MeshInstance3D.new()
		tracer.mesh = _tracer_mesh
		tracer.visible = false
		_presentation_parent().add_child(tracer)
		_tracer_pool.append(tracer)
	for _index in IMPACT_MARK_POOL_SIZE:
		var mark := MeshInstance3D.new()
		mark.mesh = _impact_mesh
		mark.visible = false
		_presentation_parent().add_child(mark)
		_impact_pool.append(mark)


func _setup_casing_resources() -> void:
	var rifle := is_rifle(kind)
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
		surface_hit: Dictionary, covered: bool) -> void:
	var controller := hitbox.get_parent() as HumanoidHitboxController
	if controller != null:
		controller.spawn_injury_effect(impact_position, normal, hitbox, surface_hit, covered)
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
	_spawn_shell_casing(eject_transform)


func _spawn_shell_casing(eject_transform: Transform3D) -> void:
	if _casing_shape == null:
		_setup_casing_resources()
	if _active_casings.size() >= MAX_ACTIVE_CASINGS:
		_remove_casing(_active_casings[0])
	var casing := RigidBody3D.new()
	var rifle := is_rifle(kind)
	casing.name = "AR15ShellCasing" if rifle else "PistolShellCasing"
	casing.collision_layer = 0
	casing.mass = 0.008 if rifle else 0.005
	casing.continuous_cd = true
	casing.add_child(_create_casing_visual())
	var collision := CollisionShape3D.new()
	collision.shape = _casing_shape
	casing.add_child(collision)
	_presentation_parent().add_child(casing)
	if is_instance_valid(_owner):
		casing.add_collision_exception_with(_owner)
	casing.global_transform = eject_transform.orthonormalized()
	var eject_basis := casing.global_basis
	casing.linear_velocity = eject_basis.x * 2.4 + Vector3.UP * 1.05 - global_basis.z * 0.25
	casing.angular_velocity = eject_basis.x * 8.0 + eject_basis.z * 14.0
	var casing_id := casing.get_instance_id()
	_active_casings.append(casing_id)
	get_tree().create_timer(CASING_LIFETIME).timeout.connect(_remove_casing.bind(casing_id))


func _create_casing_visual() -> Node3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _casing_mesh
	return mesh_instance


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
