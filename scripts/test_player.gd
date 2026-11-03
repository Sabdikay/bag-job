extends CharacterBody3D
## First-person controller used by local and networked player scene instances.

signal interaction_requested(target: Node3D)

@export var walk_speed: float = 4.0
@export var sprint_speed: float = 6.5
@export var acceleration: float = 20.0
@export var jump_speed: float = 4.5
@export var mouse_sensitivity: float = 0.002

@onready var camera: Camera3D = $Camera3D
@onready var interaction_ray: RayCast3D = $Camera3D/InteractionRay
@onready var interaction_prompt: Label = $InteractionUI/InteractionPrompt
@onready var loot_carrier: LootCarrier = get_node_or_null("Camera3D/LootCarrier") as LootCarrier

var _spawn_transform: Transform3D
var _spawn_camera_rotation: Vector3
var _is_local_player: bool
var _character_animation_player: AnimationPlayer


func _ready() -> void:
	_is_local_player = is_multiplayer_authority()
	camera.current = _is_local_player
	interaction_ray.enabled = _is_local_player
	interaction_ray.add_exception(self)
	interaction_prompt.visible = false
	_spawn_transform = global_transform
	_spawn_camera_rotation = camera.rotation
	_character_animation_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	_play_character_animation(&"Idle")
	if _is_local_player:
		_hide_local_head_meshes()
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _hide_local_head_meshes() -> void:
	const HEAD_MESH_NAMES: Array[StringName] = [&"CH_Head", &"CH_Eyes", &"CH_Hair", &"CH_Cap"]
	for mesh_name: StringName in HEAD_MESH_NAMES:
		var node: Node = find_child(String(mesh_name), true, false)
		if node is GeometryInstance3D:
			(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			(node as GeometryInstance3D).visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not _is_local_player:
		return
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif loot_carrier != null:
				loot_carrier.drop(true)
	elif event.is_action_pressed("reset_position"):
		reset_to_spawn()
	elif event.is_action_pressed("interact") and not event.is_echo():
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_request_interaction()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera.rotation.x = clampf(
			camera.rotation.x - event.relative.y * mouse_sensitivity,
			deg_to_rad(-85.0),
			deg_to_rad(85.0)
		)


func _physics_process(delta: float) -> void:
	if not _is_local_player:
		return
	if not is_on_floor():
		velocity += get_gravity() * delta

	var direction := Vector3.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		direction = global_basis * Vector3(input.x, 0.0, input.y)
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = jump_speed

	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
	move_and_slide()
	_play_character_animation(&"Walk" if Vector2(velocity.x, velocity.z).length() > 0.1 else &"Idle")
	_update_interaction_prompt()

	if global_position.y < -5.0:
		reset_to_spawn()


func _update_interaction_prompt() -> void:
	var target: Node3D = interaction_ray.get_collider() as Node3D
	var prompt: String = ""
	if loot_carrier != null:
		prompt = loot_carrier.get_prompt(target)
	if prompt.is_empty() and target != null and target.has_method("interact"):
		prompt = "Press E to interact"
	interaction_prompt.text = prompt
	interaction_prompt.visible = not prompt.is_empty() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _play_character_animation(animation_name: StringName) -> void:
	if _character_animation_player == null or not _character_animation_player.has_animation(animation_name):
		return
	if _character_animation_player.current_animation != animation_name:
		_character_animation_player.play(animation_name)


func _request_interaction() -> void:
	interaction_ray.force_raycast_update()
	var target: Node3D = interaction_ray.get_collider() as Node3D
	if loot_carrier != null:
		if loot_carrier.held_loot != null or target is CarryableLoot:
			interaction_requested.emit(target)
			loot_carrier.try_interact(target)
			return
	if target != null and target.has_method("interact"):
		interaction_requested.emit(target)
		target.call("interact", self)


func reset_to_spawn() -> void:
	if loot_carrier != null:
		loot_carrier.drop()
	global_transform = _spawn_transform
	camera.rotation = _spawn_camera_rotation
	velocity = Vector3.ZERO


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
