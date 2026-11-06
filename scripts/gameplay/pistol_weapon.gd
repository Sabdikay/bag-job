class_name PistolWeapon
extends Node3D

signal ammo_changed(ammo: int, magazine_size: int)
signal hit_confirmed(body_part: String)

@onready var pistol: CartoonPistol = $CartoonPistol
@onready var shot_audio: AudioStreamPlayer3D = $ShotAudio
@onready var cocking_audio: AudioStreamPlayer3D = $CockingAudio
@onready var loading_audio: AudioStreamPlayer3D = $LoadingAudio

@export var displayed_on_stand: bool = false

var _owner: CharacterBody3D
var _active: bool = false
var _impact_marks: Array[Node3D] = []

const EFFECT_COLLISION_MASK := 3
const MAX_IMPACT_MARKS := 48
const BULLET_TRAVEL_TIME := 0.045
const CASING_LIFETIME := 12.0


func _ready() -> void:
	pistol.gun_kick = true
	pistol.fired.connect(_on_fired)
	pistol.shell_ejected.connect(_on_shell_ejected)
	pistol.ammo_changed.connect(ammo_changed.emit)
	cocking_audio.finished.connect(_on_cocking_finished)
	visible = displayed_on_stand


func activate(actor: CharacterBody3D) -> void:
	_owner = actor
	_active = true
	visible = true
	pistol.ammo = pistol.magazine_size


func is_active() -> bool:
	return _active and is_instance_valid(_owner)


func pull_trigger() -> void:
	if is_active():
		pistol.pull_trigger()


func release_trigger() -> void:
	if is_active():
		pistol.release_trigger()


func reload() -> void:
	if is_active():
		pistol.reload()
		if pistol.is_reloading():
			_play_cocking()


func toggle_automatic() -> bool:
	pistol.automatic = not pistol.automatic
	_play_cocking()
	return pistol.automatic


func _on_fired(muzzle_transform: Transform3D) -> void:
	if not is_active():
		return
	shot_audio.play()
	var world := get_world_3d()
	if world == null:
		return
	var ray := PhysicsRayQueryParameters3D.create(
		muzzle_transform.origin,
		muzzle_transform.origin - muzzle_transform.basis.z * 100.0
	)
	ray.collision_mask = EFFECT_COLLISION_MASK
	ray.exclude = [_owner.get_rid()]
	var hit: Dictionary = world.direct_space_state.intersect_ray(ray)
	var endpoint := ray.to
	if not hit.is_empty():
		endpoint = hit["position"] as Vector3
		_spawn_impact_mark(endpoint, hit["normal"] as Vector3, hit["collider"] as Node)
	_spawn_bullet_tracer(muzzle_transform.origin, endpoint)
	var hitbox := hit.get("collider") as DamageHitbox
	if hitbox == null:
		return
	hitbox.register_hit()
	hit_confirmed.emit(hitbox.body_part)


func _spawn_bullet_tracer(start: Vector3, endpoint: Vector3) -> void:
	var tracer := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.025
	mesh.height = 0.05
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.78, 0.18)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.45, 0.05)
	material.emission_energy_multiplier = 4.0
	mesh.material = material
	tracer.mesh = mesh
	get_tree().current_scene.add_child(tracer)
	tracer.global_position = start
	var tween := create_tween()
	tween.tween_property(tracer, "global_position", endpoint, BULLET_TRAVEL_TIME)
	tween.tween_callback(tracer.queue_free)


func _spawn_impact_mark(position: Vector3, normal: Vector3, collider: Node) -> void:
	if collider is DamageHitbox:
		return
	var mark := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.04
	mesh.height = 0.08
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.03, 0.02, 0.015)
	material.roughness = 1.0
	mesh.material = material
	mark.mesh = mesh
	get_tree().current_scene.add_child(mark)
	mark.global_position = position + normal * 0.006
	mark.global_basis = Basis.looking_at(normal, Vector3.UP)
	mark.scale = Vector3(1.0, 1.0, 0.08)
	_impact_marks.append(mark)
	if _impact_marks.size() > MAX_IMPACT_MARKS:
		var oldest: Node3D = _impact_marks.pop_front() as Node3D
		if is_instance_valid(oldest):
			oldest.queue_free()


func _on_shell_ejected(eject_transform: Transform3D) -> void:
	var casing := RigidBody3D.new()
	casing.name = "PistolShellCasing"
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.018
	mesh.bottom_radius = 0.018
	mesh.height = 0.055
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.72, 0.42, 0.08)
	material.metallic = 0.7
	material.roughness = 0.3
	mesh.material = material
	mesh_instance.mesh = mesh
	casing.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.018
	shape.height = 0.055
	collision.shape = shape
	casing.add_child(collision)
	get_tree().current_scene.add_child(casing)
	casing.global_transform = eject_transform
	casing.apply_central_impulse(
		eject_transform.basis.x * 0.8
		+ eject_transform.basis.y * 0.35
		+ Vector3(0.0, 0.2, 0.0)
	)
	get_tree().create_timer(CASING_LIFETIME).timeout.connect(casing.queue_free)


func _on_cocking_finished() -> void:
	if is_active() and pistol.is_reloading():
		loading_audio.play()


func _play_cocking() -> void:
	if is_active():
		cocking_audio.play()
