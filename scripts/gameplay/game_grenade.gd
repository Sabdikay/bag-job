class_name GameGrenade
extends RigidBody3D
## Host-owned fuse and effects. Peers only simulate a short cosmetic flight.

const FUSE := 1.8
const FRAG_RADIUS := 8.0
const FLASH_RADIUS := 14.0
const FRAG_GLASS_RADIUS := 2.6
const FRAG_VEHICLE_RADIUS := 3.0
const FLASH_GLASS_RADIUS := 1.35
const FLASH_TARGETS := &"grenade_flash_targets"
const THROW_SPEED := 15.5
const CROUCHED_THROW_SPEED := 13.3
const THROW_LIFT := 0.21
const COVER_MASK := 1 | CarryableLoot.PHYSICS_LAYER
const FLIGHT_MASK := COVER_MASK | StreetCarDamage.GRENADE_LAYER
const CLEARANCE_RADIUS := 0.078 * GrenadeModel.GAMEPLAY_SCALE
const THROWER_CLEARANCE_TIME := 0.18

var kind: int
var _level: Node3D
var _serial: int
var _fuse := FUSE
var _spent := false
var _authoritative := false
var _thrower: PhysicsBody3D
var _had_contact := false
var _model: GrenadeModel
var _release_time: float = 0.0


static func spawn(level: Node3D, serial: int, grenade_kind: int, release: Transform3D, launch_velocity: Vector3, thrower: PhysicsBody3D = null) -> GameGrenade:
	var grenade := (load("res://scripts/gameplay/game_grenade.gd") as Script).new() as GameGrenade
	grenade.name = "Grenade_%d" % serial
	grenade.kind = grenade_kind
	grenade._serial = serial
	grenade._level = level
	grenade._thrower = thrower
	var parent := level.get_node_or_null("Props") as Node3D
	if parent == null:
		parent = level
	grenade.transform = parent.global_transform.affine_inverse() * release
	parent.add_child(grenade)
	if is_instance_valid(thrower):
		grenade.add_collision_exception_with(thrower)
	grenade.linear_velocity = launch_velocity
	if launch_velocity.length_squared() > 0.01:
		grenade.angular_velocity = -release.basis.x * (7.0 if grenade_kind == GrenadeModel.Kind.FRAG else 9.5) + release.basis.z * 2.5
	return grenade


func _ready() -> void:
	_authoritative = multiplayer.is_server()
	collision_layer = 0
	collision_mask = FLIGHT_MASK
	for chassis: RID in vehicle_chassis(self):
		PhysicsServer3D.body_add_collision_exception(get_rid(), chassis)
	continuous_cd = true
	max_contacts_reported = 4
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.10
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.96
	var frag := kind == GrenadeModel.Kind.FRAG
	mass = 0.32 if frag else 0.23
	var material := PhysicsMaterial.new()
	material.bounce = 0.24 if frag else 0.16
	material.friction = 0.74 if frag else 0.58
	material.rough = true
	physics_material_override = material
	var collision := CollisionShape3D.new()
	var dimensions := GrenadeModel.BODY_SIZE[kind] * GrenadeModel.GAMEPLAY_SCALE
	if frag:
		var rounded_shell := CapsuleShape3D.new()
		rounded_shell.radius = dimensions.x * 0.5
		rounded_shell.height = dimensions.y
		collision.shape = rounded_shell
	else:
		var canister := CylinderShape3D.new()
		canister.radius = dimensions.x * 0.5
		canister.height = dimensions.y
		collision.shape = canister
	collision.position.y = GrenadeModel.BODY_BOTTOM[kind] * GrenadeModel.GAMEPLAY_SCALE + dimensions.y * 0.5
	add_child(collision)
	_model = GrenadeModel.create(kind)
	_model.scale = Vector3.ONE * GrenadeModel.GAMEPLAY_SCALE
	add_child(_model)
	_model.sample(&"Release", 0.0)


static func vehicle_chassis(observer: Node3D) -> Array[RID]:
	var chassis: Array[RID] = []
	for car: StreetCar in observer.get_tree().get_nodes_in_group(StreetCar.VEHICLE_GROUP):
		if car.damage != null and car.get_world_3d() == observer.get_world_3d():
			chassis.append(car.get_rid())
	return chassis


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var touching := state.get_contact_count() > 0
	# Brief contacts with a frame edge can preserve nearly all sideways speed.
	# Soften those fast ricochets while retaining low-speed hops and rolling.
	if touching and not _had_contact and state.linear_velocity.length_squared() > 16.0:
		state.linear_velocity *= 0.50
		state.angular_velocity *= 0.72
	_had_contact = touching


func _physics_process(delta: float) -> void:
	if _spent:
		return
	if _release_time < _model.animator.current_animation_length:
		var previous := _release_time
		_release_time += delta
		_model.sample(&"Release", _release_time)
		if previous < GrenadeModel.LEVER_RELEASE_TIME and _release_time >= GrenadeModel.LEVER_RELEASE_TIME:
			_release_lever()
	_fuse -= delta
	if is_instance_valid(_thrower) and _fuse <= FUSE - THROWER_CLEARANCE_TIME:
		remove_collision_exception_with(_thrower)
		_thrower = null
	if _fuse <= 0.0 and _authoritative:
		detonate()
	elif _fuse < -3.0:
		queue_free()


func _release_lever() -> void:
	var lever := RigidBody3D.new()
	lever.name = "GrenadeLever_%d" % _serial
	lever.collision_layer = 0
	lever.collision_mask = 1
	lever.mass = 0.025
	var mesh := MeshInstance3D.new()
	mesh.mesh = _model.lever.mesh
	mesh.scale = Vector3.ONE * GrenadeModel.GAMEPLAY_SCALE
	lever.add_child(mesh)
	var bounds := mesh.mesh.get_aabb()
	var box := BoxShape3D.new()
	box.size = bounds.size * GrenadeModel.GAMEPLAY_SCALE
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = bounds.get_center() * GrenadeModel.GAMEPLAY_SCALE
	lever.add_child(collider)
	get_parent().add_child(lever)
	lever.global_transform = _model.lever_transform().orthonormalized()
	lever.linear_velocity = linear_velocity * 0.52 - global_basis.z * 1.2 + Vector3.UP * 0.85
	lever.angular_velocity = global_basis.x * 19.0
	GrenadeModel.play_foley(lever, GrenadeModel.LEVER_RELEASE_SOUND, -1.0)
	get_tree().create_timer(1.25).timeout.connect(lever.queue_free)


func detonate() -> void:
	if _spent or not _authoritative or not multiplayer.is_server():
		return
	_spent = true
	var center := global_position
	var wreck: StreetCar
	if kind == GrenadeModel.Kind.FRAG:
		wreck = _wreck_vehicles_near(center)
		_damage_actors(center, wreck)
		_break_glass(center, FRAG_GLASS_RADIUS)
		_push_loose_props(center)
		get_tree().call_group(&"ambient_incident_listeners", &"react_to_explosion", center)
	elif kind == GrenadeModel.Kind.FLASH:
		_flash_actors(center)
		_break_glass(center, FLASH_GLASS_RADIUS)
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer or not _level.has_method("finish_grenade"):
		finish(_level, _serial, kind, center, wreck != null)
	else:
		_level.finish_grenade(_serial, kind, center)


static func finish(level: Node3D, serial: int, grenade_kind: int, origin: Vector3, vehicle_blast := false) -> void:
	var parent := level.get_node_or_null("Props") as Node3D
	if parent == null:
		parent = level
	var grenade := parent.get_node_or_null("Grenade_%d" % serial) as GameGrenade
	if grenade != null:
		if grenade_kind == GrenadeModel.Kind.FRAG:
			grenade.hide()
			grenade.queue_free()
		else:
			grenade._spent = true
			grenade._model.sample(&"Release", 0.4)
			if not grenade._authoritative:
				grenade.global_position = origin
			GrenadeBurst.add_canister_vapor(grenade, grenade_kind == GrenadeModel.Kind.SMOKE)
	_spawn_burst(parent, grenade_kind, origin, vehicle_blast)


static func _spawn_burst(parent: Node3D, grenade_kind: int, origin: Vector3, vehicle_blast: bool) -> void:
	var effect := GrenadeBurst.new()
	effect.kind = grenade_kind
	effect.vehicle_blast = vehicle_blast
	effect.position = parent.to_local(origin)
	parent.add_child(effect)


static func frag_damage(distance: float) -> float:
	# Units describe the game only. Any hit within foot contact is lethal.
	return 100.0 * (1.0 - smoothstep(0.35, FRAG_RADIUS, distance))


func _wreck_vehicles_near(center: Vector3) -> StreetCar:
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return null
	var cabin_hit: StreetCar
	for car: StreetCar in get_tree().get_nodes_in_group(StreetCar.VEHICLE_GROUP):
		if car.get_world_3d() != get_world_3d() or car.damage.destroyed:
			continue
		var inside := car.damage.contains_cabin(center)
		if not inside:
			var nearest := car.damage.closest_body_point(center)
			if center.distance_squared_to(nearest) > FRAG_VEHICLE_RADIUS * FRAG_VEHICLE_RADIUS:
				continue
			var cover := _cover_ray(center, nearest)
			if not cover.is_empty() and cover.get("collider") != car:
				continue
		car.damage.destroy_from_frag(center)
		if inside:
			cabin_hit = car
		else:
			_spawn_burst(get_parent() as Node3D, kind, car.to_global(Vector3(0, 1.21, 0.42)), true)
	return cabin_hit


func _damage_actors(center: Vector3, wreck: StreetCar) -> void:
	var driver: Node3D = wreck.driver if wreck != null else null
	for controller: HumanoidHitboxController in get_tree().get_nodes_in_group("humanoid_hit_surfaces"):
		if controller.get_world_3d() != get_world_3d():
			continue
		var actor := controller.get_parent() as Node3D
		if not actor.has_method("apply_weapon_damage"):
			continue
		if wreck != null and (actor == driver or wreck.is_ancestor_of(actor)):
			actor.apply_weapon_damage(frag_damage(0.0), "blast")
			continue
		var feet := actor.global_position
		var nearest := Geometry3D.get_closest_point_to_segment(center, feet, feet + Vector3.UP * 1.3)
		var damage := frag_damage(nearest.distance_to(center))
		if damage > 0.0 and _cover_ray(center, nearest + Vector3.UP * 0.10).is_empty():
			actor.apply_weapon_damage(damage, "blast")


func _flash_actors(center: Vector3) -> void:
	for actor: Node3D in get_tree().get_nodes_in_group(FLASH_TARGETS):
		var chest := actor.global_position + Vector3.UP * 0.9
		if actor.get_world_3d() == get_world_3d() and chest.distance_squared_to(center) <= FLASH_RADIUS * FLASH_RADIUS:
			actor.apply_grenade_flash(1.0)


func _break_glass(center: Vector3, radius: float) -> void:
	for pane: Node3D in get_tree().get_nodes_in_group("blast_glass"):
		if pane.get_world_3d() != get_world_3d():
			continue
		var collision := pane.get_glass_collision() as CollisionShape3D
		if not is_instance_valid(collision) or collision.disabled:
			continue
		var box := collision.shape as BoxShape3D
		if box == null:
			continue
		var local := collision.to_local(center)
		var surface := collision.to_global(local.clamp(-box.size * 0.5, box.size * 0.5))
		if surface.distance_squared_to(center) > radius * radius:
			continue
		pane.break_glass(center)


func _push_loose_props(center: Vector3) -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = FRAG_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform.origin = center
	query.collision_mask = CarryableLoot.PHYSICS_LAYER
	var seen: Dictionary[CarryableLoot, bool] = {}
	for contact: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 64):
		var prop := contact.collider as CarryableLoot
		if prop == null or seen.has(prop):
			continue
		seen[prop] = true
		var target := prop._pickup_point()
		var offset := target - center
		var falloff := 1.0 - smoothstep(0.0, FRAG_RADIUS, offset.length())
		var cover := _cover_ray(center, target)
		if falloff > 0.0 and (cover.is_empty() or cover.get("collider") == prop):
			var outward := (offset.normalized() + Vector3.UP * 0.28).normalized()
			prop.apply_blast_push(outward * minf(16.0, prop.mass * 3.5) * falloff)


func _cover_ray(from: Vector3, to: Vector3) -> Dictionary:
	if from.distance_squared_to(to) < 0.00001:
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, to, COVER_MASK, [get_rid()])
	var space := get_world_3d().direct_space_state
	while true:
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return {}
		var node := hit.get("collider") as Node
		while is_instance_valid(node) and not node.has_method("apply_weapon_damage"):
			node = node.get_parent()
		if node == null:
			return hit
		var exclusions := query.exclude
		exclusions.append(hit.rid)
		query.exclude = exclusions
	return {}
