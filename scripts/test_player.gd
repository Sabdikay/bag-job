extends CharacterBody3D
## First-person controller used by local and networked player scene instances.

signal interaction_requested(target: Node3D)

@export var walk_speed: float = 4.0
@export var sprint_speed: float = 6.5
@export var acceleration: float = 20.0
@export var jump_speed: float = 4.5
@export var mouse_sensitivity: float = 0.002
@export var sprint_animation_speed: float = 1.35

@onready var camera: Camera3D = $Camera3D
@onready var interaction_ray: RayCast3D = $Camera3D/InteractionRay
@onready var interaction_prompt: Label = $InteractionUI/InteractionPrompt
@onready var loot_carrier: LootCarrier = get_node_or_null("Camera3D/LootCarrier") as LootCarrier

const THROW_DURATION: float = 0.35
const REACH_DURATION: float = 0.32
const FINGER_BONE_NAMES: Array[StringName] = [
	&"RightThumbMetacarpal", &"RightThumbProximal", &"RightThumbDistal",
	&"RightIndexProximal", &"RightIndexIntermediate", &"RightIndexDistal",
	&"RightMiddleProximal", &"RightMiddleIntermediate", &"RightMiddleDistal",
	&"RightRingProximal", &"RightRingIntermediate", &"RightRingDistal",
	&"RightLittleProximal", &"RightLittleIntermediate", &"RightLittleDistal",
	&"LeftThumbMetacarpal", &"LeftThumbProximal", &"LeftThumbDistal",
	&"LeftIndexProximal", &"LeftIndexIntermediate", &"LeftIndexDistal",
	&"LeftMiddleProximal", &"LeftMiddleIntermediate", &"LeftMiddleDistal",
	&"LeftRingProximal", &"LeftRingIntermediate", &"LeftRingDistal",
	&"LeftLittleProximal", &"LeftLittleIntermediate", &"LeftLittleDistal",
]
const FINGER_CURLS: Array[float] = [
	0.35, 0.65, 0.5,
	0.55, 0.8, 0.6,
	0.6, 0.85, 0.65,
	0.58, 0.8, 0.6,
	0.55, 0.75, 0.55,
	0.35, 0.65, 0.5,
	0.55, 0.8, 0.6,
	0.6, 0.85, 0.65,
	0.58, 0.8, 0.6,
	0.55, 0.75, 0.55,
]

var _spawn_transform: Transform3D
var _spawn_camera_rotation: Vector3
var _is_local_player: bool
var _character_animation_player: AnimationPlayer

var _skeleton: Skeleton3D
var _bone_right_upper: int = -1
var _bone_right_lower: int = -1
var _bone_right_hand: int = -1
var _bone_left_upper: int = -1
var _bone_left_lower: int = -1
var _bone_left_hand: int = -1
var _finger_bones: Array[int] = []

var _is_carrying: bool = false
var _carry_weight: float = 0.0
var _throw_time: float = 0.0
var _reach_time: float = 0.0
var _reported_missing_animations: Dictionary = {}


func _ready() -> void:
	process_priority = 100
	_is_local_player = is_multiplayer_authority()
	camera.current = _is_local_player
	interaction_ray.enabled = _is_local_player
	interaction_ray.add_exception(self)
	interaction_prompt.visible = false
	_spawn_transform = global_transform
	_spawn_camera_rotation = camera.rotation
	_character_animation_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	_play_character_animation(&"Idle_loop")

	var skeletons: Array[Node] = find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_skeleton = skeletons[0] as Skeleton3D
		_bone_right_upper = _skeleton.find_bone("RightUpperArm")
		_bone_right_lower = _skeleton.find_bone("RightLowerArm")
		_bone_right_hand = _skeleton.find_bone("RightHand")
		_bone_left_upper = _skeleton.find_bone("LeftUpperArm")
		_bone_left_lower = _skeleton.find_bone("LeftLowerArm")
		_bone_left_hand = _skeleton.find_bone("LeftHand")
		for bone_name: StringName in FINGER_BONE_NAMES:
			_finger_bones.append(_skeleton.find_bone(String(bone_name)))

	if loot_carrier != null:
		loot_carrier.carry_state_changed.connect(_on_carry_state_changed)
		loot_carrier.loot_thrown.connect(_on_loot_thrown)

	_enable_player_shadows()
	if _is_local_player:
		_hide_local_head_meshes()
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_carry_state_changed(is_carrying: bool) -> void:
	_is_carrying = is_carrying


func _on_loot_thrown() -> void:
	_throw_time = THROW_DURATION


func _process(delta: float) -> void:
	_update_arm_animation(delta)


func _update_arm_animation(delta: float) -> void:
	if _skeleton == null:
		return

	if _is_carrying:
		_carry_weight = move_toward(_carry_weight, 1.0, delta * 6.0)
	else:
		_carry_weight = move_toward(_carry_weight, 0.0, delta * 7.0)

	if _reach_time > 0.0:
		_reach_time = maxf(0.0, _reach_time - delta)

	var throw_impulse: float = 0.0
	if _throw_time > 0.0:
		_throw_time = maxf(0.0, _throw_time - delta)
		var progress: float = 1.0 - (_throw_time / THROW_DURATION)
		throw_impulse = sin(progress * PI)

	var reach_impulse: float = 0.0
	if _reach_time > 0.0:
		var reach_progress: float = 1.0 - (_reach_time / REACH_DURATION)
		reach_impulse = sin(reach_progress * PI)

	var look_pitch: float = clampf(camera.rotation.x, deg_to_rad(-45.0), deg_to_rad(45.0)) * 0.5

	# Right arm holding angles (deg)
	var r_upper_pitch: float = 52.0 + rad_to_deg(look_pitch) + throw_impulse * 25.0
	var r_upper_yaw: float = 5.0 - throw_impulse * 10.0
	var r_upper_roll: float = 18.0 - throw_impulse * 15.0

	var r_lower_pitch: float = 62.0 - throw_impulse * 35.0
	var r_lower_yaw: float = 0.0
	var r_lower_roll: float = 0.0

	var r_hand_pitch: float = 15.0 + throw_impulse * 10.0
	var r_hand_yaw: float = -10.0
	var r_hand_roll: float = 10.0

	# Left arm holding angles (symmetric across X)
	var l_upper_pitch: float = 52.0 + rad_to_deg(look_pitch) + throw_impulse * 25.0
	var l_upper_yaw: float = -5.0 + throw_impulse * 10.0
	var l_upper_roll: float = -18.0 + throw_impulse * 15.0

	var l_lower_pitch: float = 62.0 - throw_impulse * 35.0
	var l_lower_yaw: float = 0.0
	var l_lower_roll: float = 0.0

	var l_hand_pitch: float = 15.0 + throw_impulse * 10.0
	var l_hand_yaw: float = 10.0
	var l_hand_roll: float = -10.0

	var arm_blend: float = clampf(maxf(_carry_weight, reach_impulse * 0.75) + throw_impulse, 0.0, 1.0)
	_set_bone_rotation(_bone_right_upper, Vector3(deg_to_rad(r_upper_pitch), deg_to_rad(r_upper_yaw), deg_to_rad(r_upper_roll)), arm_blend)
	_set_bone_rotation(_bone_right_lower, Vector3(deg_to_rad(r_lower_pitch), deg_to_rad(r_lower_yaw), deg_to_rad(r_lower_roll)), arm_blend)
	_set_bone_rotation(_bone_right_hand, Vector3(deg_to_rad(r_hand_pitch), deg_to_rad(r_hand_yaw), deg_to_rad(r_hand_roll)), arm_blend)

	_set_bone_rotation(_bone_left_upper, Vector3(deg_to_rad(l_upper_pitch), deg_to_rad(l_upper_yaw), deg_to_rad(l_upper_roll)), arm_blend)
	_set_bone_rotation(_bone_left_lower, Vector3(deg_to_rad(l_lower_pitch), deg_to_rad(l_lower_yaw), deg_to_rad(l_lower_roll)), arm_blend)
	_set_bone_rotation(_bone_left_hand, Vector3(deg_to_rad(l_hand_pitch), deg_to_rad(l_hand_yaw), deg_to_rad(l_hand_roll)), arm_blend)

	var grip_blend: float = clampf(_carry_weight - throw_impulse * 0.8, 0.0, 1.0)
	for index: int in range(_finger_bones.size()):
		var bone_idx: int = _finger_bones[index]
		if bone_idx < 0:
			continue
		var curl: float = deg_to_rad(FINGER_CURLS[index] * 78.0 * grip_blend)
		_set_bone_rotation(bone_idx, Vector3(curl, 0.0, 0.0), grip_blend)


func _set_bone_rotation(bone_idx: int, target_euler: Vector3, weight: float) -> void:
	if bone_idx < 0:
		return
	var target_q := Basis.from_euler(target_euler).get_rotation_quaternion()
	var animation_q := _skeleton.get_bone_pose_rotation(bone_idx)
	_skeleton.set_bone_pose_rotation(bone_idx, animation_q.slerp(target_q, weight))


func _hide_local_head_meshes() -> void:
	const HEAD_MESH_NAMES: Array[StringName] = [&"CH_Head", &"CH_Eyes", &"CH_Hair", &"CH_Cap"]
	for mesh_name: StringName in HEAD_MESH_NAMES:
		var node: Node = find_child(String(mesh_name), true, false)
		if node is GeometryInstance3D:
			(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			(node as GeometryInstance3D).visible = true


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

	var is_sprinting: bool = Input.is_action_pressed("sprint") and direction.length_squared() > 0.01
	var speed := sprint_speed if is_sprinting else walk_speed
	velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
	move_and_slide()
	var is_moving: bool = Vector2(velocity.x, velocity.z).length() > 0.1
	_play_character_animation(
		&"Walk_loop" if is_moving else &"Idle_loop",
		sprint_animation_speed if is_sprinting else 1.0
	)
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


func _play_character_animation(animation_name: StringName, playback_speed: float = 1.0) -> void:
	if _character_animation_player == null:
		return
	var resolved_name: StringName = _resolve_animation_name(animation_name)
	if resolved_name == StringName():
		if not _reported_missing_animations.has(animation_name):
			_reported_missing_animations[animation_name] = true
			push_warning("Player animation '%s' was not found." % animation_name)
		return
	_character_animation_player.speed_scale = playback_speed
	if _character_animation_player.current_animation != resolved_name:
		_character_animation_player.play(resolved_name)


func _resolve_animation_name(requested_name: StringName) -> StringName:
	if _character_animation_player.has_animation(requested_name):
		return requested_name
	var requested_text: String = String(requested_name).to_lower()
	for available_name: StringName in _character_animation_player.get_animation_list():
		var available_text: String = String(available_name).to_lower()
		if available_text == requested_text or available_text.ends_with("/" + requested_text):
			return available_name
	var aliases: Array[StringName] = []
	if requested_name == &"Idle_loop":
		aliases = [&"Idle", &"idle_loop", &"idle"]
	elif requested_name == &"Walk_loop":
		aliases = [&"Walk", &"walk_loop", &"walk"]
	for alias: StringName in aliases:
		if _character_animation_player.has_animation(alias):
			return alias
		var alias_text: String = String(alias).to_lower()
		for available_name: StringName in _character_animation_player.get_animation_list():
			var available_text: String = String(available_name).to_lower()
			if available_text == alias_text or available_text.ends_with("/" + alias_text):
				return available_name
	return StringName()


func _enable_player_shadows() -> void:
	for node: Node in find_children("*", "GeometryInstance3D", true, false):
		var geometry: GeometryInstance3D = node as GeometryInstance3D
		if geometry != null:
			geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _request_interaction() -> void:
	interaction_ray.force_raycast_update()
	var target: Node3D = interaction_ray.get_collider() as Node3D
	if loot_carrier != null:
		if loot_carrier.held_loot != null or target is CarryableLoot:
			_reach_time = REACH_DURATION
			interaction_requested.emit(target)
			loot_carrier.try_interact(target)
			return
	if target != null and target.has_method("interact"):
		_reach_time = REACH_DURATION
		interaction_requested.emit(target)
		target.call("interact", self)


func reset_to_spawn() -> void:
	if loot_carrier != null:
		loot_carrier.drop()
	_is_carrying = false
	_carry_weight = 0.0
	_throw_time = 0.0
	_reach_time = 0.0
	global_transform = _spawn_transform
	camera.rotation = _spawn_camera_rotation
	velocity = Vector3.ZERO


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
