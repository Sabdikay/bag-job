extends Node3D
## Standalone offline test scene: F6, R to restart, Esc releases mouse.
@export var embedded: bool = false
var player: CharacterBody3D
var guards: Array[CharacterBody3D] = []
var hud: Label
var _offline_actors: bool = false

func _ready() -> void:
	if not embedded:
		add_child(preload("res://lighting/game_lighting.tscn").instantiate())
	# The showroom owns the shared wall and floor edge. Do not place a second
	# coplanar wall over it (z-fighting), or overlap the two floor surfaces.
	_box(Vector3(0.1 if embedded else 0.0, -0.2, 0), Vector3(23.8 if embedded else 24.0, 0.4, 20.8 if embedded else 24.0))
	for data: Vector3 in [Vector3(-12, 2, 0), Vector3(12, 2, 0)]:
		if embedded and data.x < 0:
			continue
		else:
			_box(Vector3(data.x, 1.8, data.z), Vector3(0.4, 3.6, 20.8 if embedded else 24.0))
	for data: Vector3 in [Vector3(0, 2, -12), Vector3(0, 2, 12)]:
		_box(Vector3(data.x, 1.8, signf(data.z) * (10.2 if embedded else 12.0)), Vector3(24, 3.6, 0.4))
	_box(Vector3(0, 1.3, 0), Vector3(4, 2.6, 2))
	_box(Vector3(-6, 0.6, -3), Vector3(2, 1.2, 3))
	_box(Vector3(6, 0.6, 3), Vector3(2, 1.2, 3))
	var region := NavigationRegion3D.new()
	var mesh := NavigationMesh.new()
	mesh.agent_radius = 0.5
	mesh.agent_height = 2.0
	mesh.agent_max_climb = 0.25
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	region.navigation_mesh = mesh
	add_child(region)
	# Bake the static sibling geometry from an explicit source root.
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	if embedded:
		# A single world-space bake includes both rooms and the walk-through
		# opening. An annex-only mesh made guards stop at the doorway.
		region.top_level = true
		region.global_transform = Transform3D.IDENTITY
		_bake_shared_navigation(region)
	else:
		for child: Node in get_children():
			if child is StaticBody3D:
				child.reparent(region)
		region.bake_navigation_mesh(true)
	for point: Vector3 in [Vector3(-6, 0, -5.2), Vector3(-7.6, 0, -3), Vector3(6, 0, 0.8), Vector3(7.6, 0, 3)]:
		var marker := Marker3D.new()
		marker.position = point
		add_child(marker)
		marker.add_to_group("guard_cover")
	_setup_actors.call_deferred()

func _bake_shared_navigation(region: NavigationRegion3D) -> void:
	# Parsing may use an editor progress task; never start it during a deferred
	# message-queue flush. Baking runs on a worker so room input stays responsive.
	await get_tree().process_frame
	if not is_instance_valid(region) or not is_inside_tree():
		return
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(region.navigation_mesh, source, get_tree().current_scene)
	NavigationServer3D.bake_from_source_geometry_data_async(region.navigation_mesh, source)

func _setup_actors() -> void:
	# Enemy replication is not implemented. Keep geometry identical online,
	# but do not create an unsynchronised, damaging host-only enemy system.
	if embedded:
		player = get_tree().current_scene.get_node_or_null("TestPlayer") as CharacterBody3D
		if player == null:
			return
	else:
		if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
			return
		_create_player()
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	_spawn_guards()
	_offline_actors = true

func _physics_process(_delta: float) -> void:
	if not embedded or not is_instance_valid(player):
		return
	var offline := multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	if _offline_actors and not offline:
		for guard: CharacterBody3D in guards:
			guard.queue_free()
		guards.clear()
		_offline_actors = false
	elif not _offline_actors and offline:
		_spawn_guards()
		_offline_actors = true

func _create_player() -> void:
	player = preload("res://scenes/player/test_player.tscn").instantiate() as CharacterBody3D
	player.name = "TestPlayer"
	player.position = Vector3(0, 0.1, 9)
	add_child(player)
	for scene: PackedScene in [preload("res://scenes/objects/ar15_weapon.tscn"), preload("res://scenes/objects/m1911_weapon.tscn")]:
		player.equip_pistol(scene.instantiate() as PistolWeapon)
	var pickup := preload("res://scenes/objects/pistol_stand.tscn").instantiate()
	add_child(pickup)
	pickup.call("interact", player)

func _spawn_guards() -> void:
	for index in range(2):
		var guard := CharacterBody3D.new()
		guard.name = "Guard%d" % index
		guard.set_script(preload("res://scripts/ai/guard_controller.gd"))
		var skin: PackedScene = load("res://scenes/characters/security_guard.tscn" if index == 0 else "res://scenes/characters/officer.tscn")
		var persona := skin.instantiate()
		if not embedded:
			persona.add_child(preload("res://scenes/characters/combat_armor.tscn").instantiate())
		persona.set("patrol_enabled", false)
		guard.add_child(persona)
		guard.position = Vector3(-5 if index == 0 else 5, 0.05, -7)
		guard.set("target_path", NodePath("../../../TestPlayer") if embedded else NodePath("../TestPlayer"))
		guard.set("patrol_points", PackedVector3Array([to_global(guard.position), to_global(Vector3(guard.position.x, 0, 7))]))
		add_child(guard)
		guards.append(guard)
	if not player.weapon_shot.is_connected(_on_player_shot):
		player.weapon_shot.connect(_on_player_shot)
	if embedded:
		return
	hud = Label.new()
	hud.position = Vector2(20, 20)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	player.health_changed.connect(func(health: float, _maximum: float) -> void: _update_hud(health))
	_update_hud(100.0)

func _on_player_shot(_at: Vector3) -> void:
	var weapon: PistolWeapon = player._pistol
	var hearing_radius := 24.0 * weapon.get_shot_noise_scale()
	for guard: CharacterBody3D in guards:
		if is_instance_valid(guard):
			guard.call("hear_noise", player.global_position, hearing_radius)

func _exit_tree() -> void:
	if not is_instance_valid(player):
		return
	if player.weapon_shot.is_connected(_on_player_shot):
		player.weapon_shot.disconnect(_on_player_shot)

func _update_hud(health: float) -> void:
	hud.text = "GUARD COMBAT LAB | Health %d | F6 restart | 1 rifle | 2 cycle pistols\nLMB fire | RMB aim | R reload | C crouch" % int(health)
	if health <= 0:
		hud.text += "\nYOU DIED — press F6 to retry"

func _unhandled_key_input(event: InputEvent) -> void:
	if not embedded and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F6:
		get_tree().reload_current_scene()

func _box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var visual := MeshInstance3D.new()
	var geometry := BoxMesh.new()
	geometry.size = size
	visual.mesh = geometry
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.19, 0.215, 0.24) if at.y < 0.0 else Color(0.43, 0.46, 0.48)
	material.roughness = 0.9
	visual.material_override = material
	body.add_child(visual)
	add_child(body)
