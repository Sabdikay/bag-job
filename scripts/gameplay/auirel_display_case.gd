class_name AuirelDisplayCase
extends AuirelMovableFurniture

signal jewelry_collection_requested(pickup: AuirelJewelryPickup, actor: CharacterBody3D)

var broken: bool = false
var _model: Node3D
var _glazing: MeshInstance3D
var _glass_collision: CollisionShape3D
var _glass_target: Area3D
var _parked: bool = false


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _has_authority() and sleeping and not freeze and not _reset_requested:
		# Keep the settled cabinet fixed when breaking glass rebuilds its collider.
		_parked = true
		freeze = true


func _is_pickup_locked() -> bool:
	return freeze and not _parked


func try_pick_up(actor: CharacterBody3D, view: Camera3D, anchor: Node3D) -> bool:
	if not super.try_pick_up(actor, view, anchor):
		return false
	if _parked:
		_parked = false
		freeze = false
		sleeping = false
	return true


func configure_weight(glass_size: Vector3) -> void:
	can_be_lifted = false
	throwable = false
	keep_upright = true
	mass = clampf(glass_size.x * glass_size.z * 37.0, 26.0, 90.0)
	grip_strength_required = clampf(mass * 0.3, 12.0, 28.0)
	movement_resistance = 1.55


func configure_display(model: Node3D, glass_bounds: AABB) -> void:
	_model = model
	var mesh := _model.get_child(0) as MeshInstance3D
	_glazing = _separate_surfaces(mesh, func(mat: Material) -> bool:
		return mat is BaseMaterial3D and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
	assert(_glazing != null, "Auirel case GLB must contain transparent glass.")
	_glazing.name = "Glazing"
	_glazing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for surface: int in _glazing.mesh.get_surface_count():
		var material := _glazing.mesh.surface_get_material(surface).duplicate() as BaseMaterial3D
		var tint := material.albedo_color
		tint.a = 0.10
		material.albedo_color = tint
		material.cull_mode = BaseMaterial3D.CULL_BACK
		material.metallic_specular = 0.24
		_glazing.set_surface_override_material(surface, material)
	_add_display_light(glass_bounds)
	_glass_collision = _make_box(glass_bounds, "GlassCollision")
	add_child(_glass_collision)
	add_to_group("blast_glass")
	_glass_target = AuirelGlassTarget.new()
	_glass_target.name = "GlassInteraction"
	_glass_target.collision_layer = 4
	_glass_target.collision_mask = 0
	_glass_target.monitoring = false
	_glass_target.monitorable = false
	# Put the ray target just outside the solid glass envelope.
	_glass_target.add_child(_make_box(glass_bounds.grow(0.018), "RayTarget"))
	add_child(_glass_target)


func _add_display_light(glass_bounds: AABB) -> void:
	# The opal strips are part of the model. The actual light stays with the case
	# when it moves and lights the tray from above, at the height of the strips.
	var size := glass_bounds.size
	var light := AreaLight3D.new()
	light.name = "DisplayLight"
	light.position = glass_bounds.get_center() + Vector3(0, size.y * 0.5 - 0.028, size.z * 0.09)
	light.rotation_degrees.x = -90.0
	light.area_size = Vector2(size.x * 0.78, size.z * 0.63)
	light.area_range = 0.76
	light.area_attenuation = 0.72
	light.area_normalize_energy = false
	light.light_color = Color(1.0, 0.94, 0.83)
	light.light_energy = 1.45
	light.light_specular = 0.55
	add_child(light)


func get_glass_collision() -> CollisionShape3D:
	return _glass_collision


func break_from_hit(shape_index: int) -> bool:
	if broken or shape_index < 0:
		return false
	return shape_owner_get_owner(shape_find_owner(shape_index)) == _glass_collision and break_glass()


func break_glass(blast_origin: Vector3 = Vector3.INF) -> bool:
	if broken or not multiplayer.is_server() or not is_multiplayer_authority():
		return false
	broken = true
	_glazing.hide()
	_glass_collision.set_deferred("disabled", true)
	_glass_target.collision_layer = 0
	AuirelGlassShards.burst(self, _glass_collision, 26, blast_origin)
	for display: Node in _model.get_children():
		if not display is Node3D or display is MeshInstance3D:
			continue
		var slots := display.get_node_or_null("Slots") as Node3D
		if slots != null:
			var ring_count: int = 0
			for slot: Node in slots.get_children():
				if slot is Marker3D and slot.get_child_count() > 0:
					ring_count += 1
			if ring_count > 0:
				_add_pickup(&"ring", slots, ring_count)
		else:
			var necklace := display.get_node_or_null("Cushion/NecklaceMount/Necklace") as Node3D
			if necklace != null:
				_add_pickup(&"necklace", necklace, 1)
	return true


func _add_pickup(kind: StringName, model: Node3D, quantity: int) -> void:
	if model == null:
		return
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.push_front(model)
	var bounds := AABB()
	for mesh: MeshInstance3D in meshes:
		if not mesh.is_visible_in_tree():
			continue
		var part := global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		bounds = part if not bounds.has_volume() else bounds.merge(part)
	if not bounds.has_volume():
		return
	var pickup := AuirelJewelryPickup.new()
	pickup.name = "JewelryPickup"
	pickup.configure(kind, model, bounds, quantity)
	pickup.collection_requested.connect(jewelry_collection_requested.emit)
	add_child(pickup, true)


func _make_box(bounds: AABB, label: String) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = bounds.size
	var collider := CollisionShape3D.new()
	collider.name = label
	collider.shape = shape
	collider.position = bounds.get_center()
	return collider


func _separate_surfaces(node: MeshInstance3D, select: Callable) -> MeshInstance3D:
	if node == null or not node.mesh is ArrayMesh:
		return null
	var original := node.mesh as ArrayMesh
	var kept := ArrayMesh.new()
	var separated := ArrayMesh.new()
	for surface: int in original.get_surface_count():
		var material := node.get_active_material(surface)
		var output := separated if select.call(material) else kept
		output.add_surface_from_arrays(original.surface_get_primitive_type(surface), original.surface_get_arrays(surface))
		output.surface_set_material(output.get_surface_count() - 1, material)
	if separated.get_surface_count() == 0:
		return null
	node.mesh = kept
	var mesh := MeshInstance3D.new()
	mesh.mesh = separated
	node.add_child(mesh)
	return mesh
