extends CharacterBody3D
## First-person controller used by local and networked player scene instances.

signal interaction_requested(target: Node3D)
signal pistol_equipped()
signal weapon_shot(origin: Vector3)
signal health_changed(health: float, maximum_health: float)
signal player_died()

@export var walk_speed: float = 4.0
@export var sprint_speed: float = 6.5
@export var crouch_speed: float = 2.2
@export var acceleration: float = 20.0
@export var jump_speed: float = 4.5
@export var mouse_sensitivity: float = 0.002
@export var interaction_crosshair: Control
@export var sprint_animation_speed: float = 1.0
@export var owner_peer_id: int = 1
@export var maximum_health: float = 100.0
@export_range(1.0, 100.0, 0.5) var furniture_grip_strength: float = 36.0

const STANDING_HEIGHT: float = 1.8
const CROUCH_HEIGHT: float = 1.2
const STANDING_CAMERA_Y: float = 1.42
const CROUCH_CAMERA_Y: float = 0.92
const CROUCH_TRANSITION_SPEED: float = 5.0
const CROUCH_HIP_DROP: float = 0.48

@onready var camera: Camera3D = $Camera3D
@onready var interaction_ray: RayCast3D = $Camera3D/InteractionRay
@onready var interaction_prompt: Label = $InteractionUI/InteractionPrompt
@onready var loot_carrier: LootCarrier = get_node_or_null("Camera3D/LootCarrier") as LootCarrier
@onready var pistol_mount: PistolAim = get_node_or_null("Camera3D/PistolMount") as PistolAim
@onready var _body_model: Node3D = get_node_or_null("CoolGuy")
@onready var _damage_hitboxes: Node3D = get_node_or_null("DamageHitboxes")
@onready var _duffel_mount: Marker3D = get_node_or_null("DuffelBackMount")
@onready var _duffel_standing_y: float = _duffel_mount.position.y if _duffel_mount != null else 0.0

const THROW_DURATION: float = 0.35
const REACH_DURATION: float = 0.32
const SAFE_GRIP_OUTWARD_OFFSET: float = 0.32
const SAFE_GRIP_TOWARD_PLAYER_OFFSET: float = 0.18
const TAUNT_DURATION: float = 1.8
const TAUNT_BLEND_SPEED_IN: float = 8.5
const TAUNT_BLEND_SPEED_OUT: float = 5.5
const MAX_LOOK_PITCH := deg_to_rad(85.0)
const SPRINT_LOCOMOTION := preload("res://assets/characters/cool_guy/sprint_locomotion.tres")
const PISTOL_LOCOMOTION := preload("res://assets/characters/cool_guy/pistol_locomotion.tres")
const BODY_PISTOL := preload("res://scenes/objects/pistol_body.tscn")
const VIEW_PISTOL := preload("res://scenes/objects/pistol_weapon.tscn")
const RIFLE_LOCOMOTION := preload("res://assets/characters/cool_guy/ar15_locomotion.tres")
const VECTOR_LOCOMOTION := preload("res://assets/weapons/kriss_vector/locomotion.tres")
const MP5_LOCOMOTION := preload("res://assets/weapons/mp5/locomotion.tres")
const REMINGTON_870_LOCOMOTION := preload("res://assets/weapons/remington_870/locomotion.tres")
const BODY_AR15 := preload("res://scenes/objects/ar15_body.tscn")
const VIEW_AR15 := preload("res://scenes/objects/ar15_weapon.tscn")
const VIEW_M1911 := preload("res://scenes/objects/m1911_weapon.tscn")
const VECTOR_PICKUP := preload("res://scenes/objects/vector_pickup.tscn")
const BODY_DESERT_EAGLE := preload("res://assets/weapons/desert_eagle/desert_eagle.glb")
const DESERT_EAGLE_GRIP := preload("res://assets/weapons/desert_eagle/grip.gd")
const WEAPON_SCENES := {
	PistolWeapon.Kind.PISTOL: VIEW_PISTOL, PistolWeapon.Kind.AR15: VIEW_AR15, PistolWeapon.Kind.M1911: VIEW_M1911,
	PistolWeapon.Kind.HK416: preload("res://scenes/objects/hk416_weapon.tscn"),
	PistolWeapon.Kind.SCAR_L: preload("res://scenes/objects/scar_l_weapon.tscn"),
	PistolWeapon.Kind.AK103: preload("res://scenes/objects/ak103_weapon.tscn"),
	PistolWeapon.Kind.DESERT_EAGLE: preload("res://scenes/objects/desert_eagle_weapon.tscn"),
	PistolWeapon.Kind.VECTOR: preload("res://scenes/objects/vector_weapon.tscn"),
	PistolWeapon.Kind.MP5: preload("res://scenes/objects/mp5_weapon.tscn"),
	PistolWeapon.Kind.REMINGTON_870: preload("res://scenes/objects/remington_870_weapon.tscn"),
	PistolWeapon.Kind.AA12: preload("res://scenes/objects/aa12_weapon.tscn"),
}
var _body_m1911: ModularSidearmAction
var _body_original_pistol: ModularSidearmAction
var _body_desert_eagle: Node3D

enum TauntHand { RIGHT, LEFT, BOTH }
enum TauntTriggerMode { TIMED, HOLD }

@export var taunt_hand: TauntHand = TauntHand.BOTH
@export var taunt_mode: TauntTriggerMode = TauntTriggerMode.TIMED

const TAUNT_FINGER_ROTATIONS: Array[Vector3] = [
	# Right-hand offsets from the rig's rest pose, in finger bone order.
	# The finger hinges flex toward the palm along negative local X.
	# Thumb crosses over the folded index finger.
	Vector3(-0.44, 0.01, -0.46),
	Vector3(-0.29, 0.02, -0.64),
	Vector3(-0.02, 0.0, -0.19),
	# Index
	Vector3(-1.40, 0.0, -0.09),
	Vector3(-1.50, 0.0, 0.0),
	Vector3(-0.78, 0.0, 0.0),
	# Middle extends against the rig's natural resting curl.
	Vector3(0.19, 0.0, 0.025),
	Vector3(0.17, 0.0, 0.0),
	Vector3(0.21, 0.0, 0.0),
	# Ring
	Vector3(-1.24, 0.0, 0.11),
	Vector3(-1.50, 0.0, 0.0),
	Vector3(-0.77, 0.0, 0.0),
	# Little
	Vector3(-1.29, 0.0, 0.20),
	Vector3(-1.50, 0.0, 0.0),
	Vector3(-0.80, 0.0, 0.0),
]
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
# Proximal, intermediate and distal curl around the edge of a board.
const FURNITURE_FINGER_CURL := Vector3(23.0, 47.0, 24.0)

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
var _bone_hips: int = -1
var _bone_right_upper_leg: int = -1
var _bone_right_lower_leg: int = -1
var _bone_right_foot: int = -1
var _bone_left_upper_leg: int = -1
var _bone_left_lower_leg: int = -1
var _bone_left_foot: int = -1
var _finger_bones: Array[int] = []
var _right_hand_ik: SkeletonIK3D
var _left_hand_ik: SkeletonIK3D
var _right_hand_target: Node3D
var _left_hand_target: Node3D
var _right_foot_target: Node3D
var _left_foot_target: Node3D

var _hands_occupied: bool = false
var _cash_reach_time: float = 0.0
var pocket_cash: int = 0:
	set(value):
		var gained: int = value - pocket_cash
		pocket_cash = maxi(0, value)
		if gained > 0 and is_node_ready():
			_cash_reach_time = 0.35
			if _is_local_player:
				show_interaction_message("+$%d pocketed — not secured" % gained)
var _carry_weight: float = 0.0
var _throw_time: float = 0.0
var _reach_time: float = 0.0
var _taunt_timer: float = 0.0
var _taunt_weight: float = 0.0
var _is_taunting: bool = false
var _joint_effect: CanvasLayer
var _smoking_visual: SmokingVisual
var _smoking_session: Node
var _smoke_kind: int = 0
var _smoke_state: int = SmokingVisual.OFF
var _last_smoke_tap_ms: int = -1000
var _reported_missing_animations: Dictionary = {}
var _safe_carrier: CarryableSafe
var _safe_carrying: bool = false
var _safe_handle: Node3D
var _interaction_message: String = ""
var _interaction_message_time: float = 0.0
var _server_movement: Vector2 = Vector2.ZERO
var _server_sprinting: bool = false
var _time_since_sprint: float = INF
var _server_jumping: bool = false
var _server_crouching: bool = false
var _server_interacting: bool = false
var _dragged_corpse: Node3D
var _packing_input_ms: int = 0
var _packing_station: CashPackingStation
var _restart_input_blocked: bool = false
var _initial_body_transform: Transform3D
var _server_jump_was_pressed: bool = false
var _look_yaw: float = 0.0
var _look_pitch: float = 0.0
var _pistol: PistolWeapon
var _owned_weapons: Dictionary[PistolWeapon.Kind, PistolWeapon] = {}
var weapon_inventory_mask: int = 0
var joint_stock: int = 0
var cigar_stock: int = 0
var preferred_smoke_kind: int = 3
var inventory_smoking: bool = false
var _pistol_hands: PistolHands
var _body_pistol: BoneAttachment3D
var _body_pistol_aim: PistolBodyAim
var _body_ar15: BoneAttachment3D
var _body_ar15_model: HK416Model
var _body_hk416_model: HK416Model
var _body_scar_l_model: SCARLModel
var _body_ak103_model: AK103Model
var _body_vector_model: VectorModel
var _body_mp5_model: SMGModel
var _body_shotgun_model: Remington870Model
var _body_aa12_model: AA12Model
var _weapon_after_stow: PistolWeapon
var shotgun_action := Vector3.ZERO
var shotgun_modules := 0
var aa12_action := Vector4.ZERO
var aa12_modules := 0
var scar_l_action := Vector3(0.0, -1.0, 0.0)
var ak103_action := Vector3(0.0, -1.0, 0.0)
var _body_rifle_model: HK416Model:
	get:
		match equipped_weapon_kind:
			PistolWeapon.Kind.HK416: return _body_hk416_model
			PistolWeapon.Kind.SCAR_L: return _body_scar_l_model
			PistolWeapon.Kind.AK103: return _body_ak103_model
			PistolWeapon.Kind.AR15: return _body_ar15_model
			_: return null
var _module_menu: WeaponModulesMenu
var rifle_modules := 0
var vector_modules := 0
var mp5_modules := 0
var beretta_modules := 0
var m1911_modules := 0
var _body_ar15_aim: PistolBodyAim
var pistol_drawn: bool = false
var pistol_aim_offset := Vector2.ZERO
var weapon_pullback := 0.0
var equipped_weapon_kind: PistolWeapon.Kind = PistolWeapon.Kind.PISTOL
var locomotion_animation: StringName = &"Idle_loop"
var _locomotion_velocity := Vector2.ZERO
var furniture_path := NodePath()
var _furniture_ik_weight: float = 0.0
var _damage_feedback: CanvasLayer
var _injuries: BulletInjuries
var _health: float
var _is_dead: bool = false
var _death_tween: Tween
var is_crouching: bool = false
var _crouch_weight: float = 0.0
var _crouch_blend: float = 0.0
var _standing_collision_position: Vector3
var _standing_camera_position: Vector3
var _standing_hitbox_position: Vector3


func _enter_tree() -> void:
	_character_animation_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	# Footsteps installs its contact tracks in the child _ready() callback.
	if _character_animation_player != null and _resolve_animation_name(&"Run_loop").is_empty():
		_character_animation_player.add_animation_library(&"sprint", SPRINT_LOCOMOTION)


func _ready() -> void:
	process_priority = 100
	_injuries = BulletInjuries.new()
	_injuries.name = "BulletInjuries"
	add_child(_injuries)
	_injuries.setup(get_node("DamageHitboxes"))
	_damage_feedback = preload("res://scripts/presentation/damage_feedback.gd").new()
	add_child(_damage_feedback)
	_injuries.fatal_bleeding.connect(func() -> void: apply_weapon_damage(_health, "bleed_out"))
	_health = maximum_health
	if _body_model != null:
		_initial_body_transform = _body_model.transform
	_enable_player_shadows()
	configure_network_owner(owner_peer_id)
	interaction_ray.add_exception(self)
	interaction_prompt.visible = false
	_spawn_transform = global_transform
	_spawn_camera_rotation = camera.rotation
	_standing_collision_position = _collision_shape().position
	_standing_camera_position = camera.position
	if _damage_hitboxes != null:
		_standing_hitbox_position = _damage_hitboxes.position
	_collision_shape().shape = _collision_shape().shape.duplicate()
	_look_yaw = rotation.y
	_look_pitch = camera.rotation.x
	if _character_animation_player != null:
		_character_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_play_character_animation(&"Idle_loop")

	var skeletons: Array[Node] = find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_skeleton = skeletons[0] as Skeleton3D
		_smoking_visual = SmokingVisual.new()
		_smoking_visual.name = "SmokingVisual"
		add_child(_smoking_visual)
		_smoking_visual.setup(_skeleton, camera)
		_smoking_session = preload("res://scripts/gameplay/smoking_session.gd").new()
		_smoking_session.name = "SmokingSession"
		add_child(_smoking_session)
		_joint_effect = preload("res://scripts/presentation/joint_intoxication.gd").new()
		_joint_effect.name = "JointEffect"
		add_child(_joint_effect)
		_bone_right_upper = _skeleton.find_bone("RightUpperArm")
		_bone_right_lower = _skeleton.find_bone("RightLowerArm")
		_bone_right_hand = _skeleton.find_bone("RightHand")
		_bone_left_upper = _skeleton.find_bone("LeftUpperArm")
		_bone_left_lower = _skeleton.find_bone("LeftLowerArm")
		_bone_left_hand = _skeleton.find_bone("LeftHand")
		_bone_hips = _skeleton.find_bone("Hips")
		_bone_right_upper_leg = _skeleton.find_bone("RightUpperLeg")
		_bone_right_lower_leg = _skeleton.find_bone("RightLowerLeg")
		_bone_right_foot = _skeleton.find_bone("RightFoot")
		_bone_left_upper_leg = _skeleton.find_bone("LeftUpperLeg")
		_bone_left_lower_leg = _skeleton.find_bone("LeftLowerLeg")
		_bone_left_foot = _skeleton.find_bone("LeftFoot")
		_finger_bones.clear()
		for bone_name: StringName in FINGER_BONE_NAMES:
			_finger_bones.append(_skeleton.find_bone(String(bone_name)))
		_setup_hand_ik()
		_setup_crouch_leg_ik()
		if pistol_mount != null and _character_animation_player != null:
			_character_animation_player.add_animation_library(&"pistol", PISTOL_LOCOMOTION)
			_character_animation_player.add_animation_library(&"desert_eagle", DESERT_EAGLE_GRIP.LOCOMOTION)
			_character_animation_player.add_animation_library(&"ar15", RIFLE_LOCOMOTION)
			_character_animation_player.add_animation_library(&"vector", VECTOR_LOCOMOTION)
			_character_animation_player.add_animation_library(&"mp5", MP5_LOCOMOTION)
			_character_animation_player.add_animation_library(&"remington_870", REMINGTON_870_LOCOMOTION)
			_body_pistol = BODY_PISTOL.instantiate() as BoneAttachment3D
			_skeleton.add_child(_body_pistol)
			_body_pistol.find_child("AnimationPlayer", true, false).name = "PistolAnimationPlayer"
			_body_original_pistol = _body_pistol.get_child(0) as ModularSidearmAction
			_body_m1911 = preload("res://assets/weapons/m1911/m1911_action.tscn").instantiate() as ModularSidearmAction
			_body_m1911.transform = M1911Grip.RIGHT_HAND.inverse()
			_body_m1911.hide()
			_body_pistol.add_child(_body_m1911)
			_body_m1911.anim.name = "M1911AnimationPlayer"
			_body_desert_eagle = BODY_DESERT_EAGLE.instantiate() as Node3D
			_body_desert_eagle.transform = DESERT_EAGLE_GRIP.WEAPON_IN_HAND
			_body_desert_eagle.hide()
			_body_pistol.add_child(_body_desert_eagle)
			_body_ar15 = BODY_AR15.instantiate() as BoneAttachment3D
			_body_ar15_model = _body_ar15.get_node("CartoonAR15") as HK416Model
			_body_hk416_model = _body_ar15.get_node("HK416") as HK416Model
			var hk416_grip := _body_hk416_model.get_node("RightHandGrip") as Marker3D
			_body_hk416_model.transform = hk416_grip.transform.affine_inverse()
			_body_scar_l_model = _body_ar15.get_node(^"SCARL") as SCARLModel
			var scar_l_grip := _body_scar_l_model.get_node(^"RightHandGrip") as Marker3D
			_body_scar_l_model.transform = scar_l_grip.transform.orthonormalized().inverse()
			_body_ak103_model = _body_ar15.get_node(^"AK103") as AK103Model
			_body_ak103_model.transform = _body_ak103_model.body_mount_transform
			_body_vector_model = _body_ar15.get_node(^"Vector") as VectorModel
			var vector_grip := _body_vector_model.get_node(^"RightHandGrip") as Marker3D
			_body_vector_model.transform = vector_grip.transform.affine_inverse()
			_body_mp5_model = _body_ar15.get_node(^"MP5") as SMGModel
			var mp5_grip := _body_mp5_model.get_node(^"RightHandGrip") as Marker3D
			_body_mp5_model.transform = mp5_grip.transform.affine_inverse()
			_body_shotgun_model = _body_ar15.get_node(^"Remington870") as Remington870Model
			var shotgun_grip := _body_shotgun_model.get_node(^"RightHandGrip") as Marker3D
			_body_shotgun_model.transform = shotgun_grip.transform.orthonormalized().inverse()
			_body_aa12_model = _body_ar15.get_node(^"AA12") as AA12Model
			var aa12_grip := _body_aa12_model.get_node(^"RightHandGrip") as Marker3D
			_body_aa12_model.transform = aa12_grip.transform.orthonormalized().inverse()
			_skeleton.add_child(_body_ar15)
			_body_pistol_aim = _setup_body_weapon_aim(_body_pistol, &"BodyPistolAim")
			_body_ar15_aim = _setup_body_weapon_aim(_body_ar15, &"BodyAR15Aim")
			_update_body_pistol_shadows()

	if loot_carrier != null:
		loot_carrier.carry_state_changed.connect(_on_carry_state_changed)
		loot_carrier.loot_thrown.connect(_on_loot_thrown)

	if pistol_mount != null:
		pistol_mount.visible = false
	if _is_local_player:
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED



func _on_game_settings_changed() -> void:
	if _is_local_player:
		var game_settings := get_node_or_null("/root/GameSettings")
		if game_settings != null:
			taunt_hand = game_settings.get_taunt_hand_enum() as TauntHand


func configure_network_owner(peer_id: int) -> void:
	owner_peer_id = peer_id
	var multiplayer_api: MultiplayerAPI = get_multiplayer()
	_is_local_player = multiplayer_api != null and owner_peer_id == multiplayer_api.get_unique_id()
	camera.current = _is_local_player
	camera.cull_mask &= ~PlayerViewLayers.EXTERNAL_BODY
	if _is_local_player:
		var game_settings := get_node_or_null("/root/GameSettings")
		if game_settings != null:
			taunt_hand = game_settings.get_taunt_hand_enum() as TauntHand
			if not game_settings.settings_changed.is_connected(_on_game_settings_changed):
				game_settings.settings_changed.connect(_on_game_settings_changed)
	interaction_ray.enabled = _is_local_player or (multiplayer_api != null and multiplayer_api.is_server())
	_update_head_visibility()
	_update_body_pistol_shadows()
	interaction_prompt.visible = false
	if _is_local_player and interaction_crosshair != null:
		interaction_crosshair.visible = not _is_pistol_drawn()


func _on_carry_state_changed(is_carrying: bool) -> void:
	_hands_occupied = is_carrying
	var furniture := loot_carrier.held_loot as PhysicalFurniture
	furniture_path = get_path_to(furniture) if furniture != null else NodePath()


func _on_loot_thrown() -> void:
	_throw_time = THROW_DURATION


func set_safe_carrying(is_carrying: bool, safe: CarryableSafe, handle: Node3D) -> void:
	_safe_carrying = is_carrying
	_safe_carrier = safe
	_safe_handle = handle


func show_interaction_message(message: String) -> void:
	_interaction_message = message
	_interaction_message_time = 2.5


func _process(delta: float) -> void:
	_interaction_message_time = maxf(0.0, _interaction_message_time - delta)
	if _interaction_message_time <= 0.0:
		_interaction_message = ""
	_update_locomotion_animation()
	var furniture := _held_furniture()
	_update_furniture_body(furniture, delta)
	# Evaluate a fresh animation pose before procedural offsets and IK. Otherwise
	# a foot target can sample last frame's solved pose and feed it back into IK.
	if _skeleton != null:
		_skeleton.clear_bones_global_pose_override()
		_skeleton.reset_bone_poses()
	if _character_animation_player != null:
		_character_animation_player.advance(delta)
	_update_crouch_presentation(delta)
	# Camera height must be final before the viewmodel caches world-space
	# hand IK targets. Updating it afterwards left wrists one frame behind.
	_update_pistol_presentation(delta)
	_update_hand_ik(furniture, delta)
	_update_arm_animation(delta)


func _held_furniture() -> PhysicalFurniture:
	if furniture_path.is_empty():
		return null
	return get_node_or_null(furniture_path) as PhysicalFurniture


func get_furniture_grip_strength() -> float:
	return furniture_grip_strength


func _update_furniture_body(furniture: PhysicalFurniture, delta: float) -> void:
	if _body_model == null:
		return
	var target := _initial_body_transform
	if furniture != null:
		var toward := furniture.grip_center() - global_position
		var yaw := atan2(-toward.x, -toward.z) - global_rotation.y
		target.basis = target.basis.rotated(Vector3.UP, yaw)
		toward.y = 0.0
		target.origin += global_basis.inverse() * toward.normalized() * 0.12
		if furniture.hold_mode == PhysicalFurniture.Mode.DRAG:
			target.origin.y -= 0.08
	elif _is_dead or _body_model.transform.is_equal_approx(target):
		return
	_body_model.transform = _body_model.transform.interpolate_with(target, minf(delta * 12.0, 1.0))


func _update_pistol_presentation(delta: float) -> void:
	if pistol_mount == null:
		return
	var drawn := _is_pistol_drawn()
	if multiplayer.is_server():
		pistol_drawn = drawn
		var shotgun := _pistol as Remington870Weapon
		if shotgun != null:
			shotgun.set_action_available(drawn)
			shotgun_action = shotgun.get_action_sample()
			shotgun_modules = shotgun.get_module_mask()
		else:
			shotgun_action = Vector3.ZERO
		var aa12 := _pistol as AA12Weapon
		if aa12 != null:
			aa12.set_action_available(drawn)
			aa12_action = aa12.get_action_sample()
			aa12_modules = aa12.get_module_mask()
		if _pistol is SCARLWeapon:
			scar_l_action = _pistol.get_action_sample()
		elif _pistol is AK103Weapon:
			ak103_action = _pistol.get_action_sample()
		if _pistol is HK416Weapon:
			rifle_modules = _pistol.get_module_mask()
		elif _pistol is VectorWeapon:
			vector_modules = _pistol.get_module_mask()
		elif _pistol is MP5Weapon:
			mp5_modules = _pistol.get_module_mask()
		elif _pistol is BerettaWeapon:
			beretta_modules = _pistol.get_module_mask()
		elif _pistol is M1911Weapon:
			m1911_modules = _pistol.get_module_mask()
		if not drawn:
			pistol_aim_offset = Vector2.ZERO
			weapon_pullback = 0.0
	var rifle := PistolWeapon.is_rifle(equipped_weapon_kind)
	var long_gun := PistolWeapon.uses_long_gun_pose(equipped_weapon_kind)
	if drawn and long_gun and _smoke_state == SmokingVisual.HAND:
		if multiplayer.is_server():
			server_taunt(_smoke_kind, SmokingVisual.MOUTH)
		else:
			_start_taunt(_smoke_kind, SmokingVisual.MOUTH)
	if _body_pistol != null:
		_body_pistol.visible = drawn and not long_gun
		_body_m1911.visible = equipped_weapon_kind == PistolWeapon.Kind.M1911
		_body_m1911.set_modules(m1911_modules)
		_body_original_pistol.visible = equipped_weapon_kind == PistolWeapon.Kind.PISTOL
		_body_original_pistol.set_modules(beretta_modules)
		_body_desert_eagle.visible = equipped_weapon_kind == PistolWeapon.Kind.DESERT_EAGLE
		_body_ar15.visible = drawn and long_gun
		_body_ar15_model.visible = equipped_weapon_kind == PistolWeapon.Kind.AR15
		_body_hk416_model.visible = equipped_weapon_kind == PistolWeapon.Kind.HK416
		if _body_rifle_model != null:
			_body_rifle_model.set_modules(rifle_modules)
		var scar_l_was_visible := _body_scar_l_model.visible
		_body_scar_l_model.visible = drawn and equipped_weapon_kind == PistolWeapon.Kind.SCAR_L
		if _body_scar_l_model.visible:
			_body_scar_l_model.sample_pose(scar_l_action.x, scar_l_action.y)
			if _body_scar_l_model.sample_shot(int(scar_l_action.z), scar_l_was_visible) and not _is_local_player:
				_body_scar_l_model.play_body_shot(not multiplayer.is_server())
		var ak103_was_visible := _body_ak103_model.visible
		_body_ak103_model.visible = drawn and equipped_weapon_kind == PistolWeapon.Kind.AK103
		if _body_ak103_model.visible:
			_body_ak103_model.sample_pose(ak103_action.x, ak103_action.y)
			if _body_ak103_model.sample_shot(int(ak103_action.z), ak103_was_visible) and not _is_local_player:
				_body_ak103_model.play_body_shot(not multiplayer.is_server())
		_body_vector_model.visible = equipped_weapon_kind == PistolWeapon.Kind.VECTOR
		_body_mp5_model.visible = equipped_weapon_kind == PistolWeapon.Kind.MP5
		_body_shotgun_model.visible = equipped_weapon_kind == PistolWeapon.Kind.REMINGTON_870
		if _body_shotgun_model.visible:
			_body_shotgun_model.set_modules(shotgun_modules)
			_body_shotgun_model.sample(int(shotgun_action.x) as Remington870Model.Action, shotgun_action.y, shotgun_action.z)
		var aa12_was_visible := _body_aa12_model.visible
		_body_aa12_model.visible = drawn and equipped_weapon_kind == PistolWeapon.Kind.AA12
		if _body_aa12_model.visible:
			_body_aa12_model.set_modules(aa12_modules)
			_body_aa12_model.sample(int(aa12_action.x) as AA12Model.Action, aa12_action.y, aa12_action.z)
			if _body_aa12_model.sync_shot(int(aa12_action.w)) and aa12_was_visible:
				if not multiplayer.is_server() and not _is_local_player:
					(_body_aa12_model.get_node(^"Muzzle/Flash") as AR15MuzzleFlash).burst()
					(_body_aa12_model.get_node(^"ShotAudio") as AudioStreamPlayer3D).play()
		if equipped_weapon_kind == PistolWeapon.Kind.VECTOR:
			_body_vector_model.set_modules(vector_modules)
		elif equipped_weapon_kind == PistolWeapon.Kind.MP5:
			_body_mp5_model.set_modules(mp5_modules)
	var show_hands := drawn and _is_local_player
	if show_hands and not multiplayer.is_server() and (_pistol == null or _pistol.kind != equipped_weapon_kind):
		# The server holds the actual weapon. This copy supplies the guest's view.
		if _pistol != null:
			_pistol.hide()
			pistol_mount.restore_weapon_shadows()
			_pistol.queue_free()
		var view_scene: PackedScene = WEAPON_SCENES[equipped_weapon_kind]
		_pistol = view_scene.instantiate() as PistolWeapon
		pistol_mount.mount_weapon(_pistol)
		_pistol.visible = true
	if show_hands and not multiplayer.is_server():
		if _pistol is M1911Weapon:
			_pistol.set_modules(m1911_modules)
		elif _pistol is VectorWeapon:
			_pistol.set_modules(vector_modules)
		elif _pistol is MP5Weapon:
			_pistol.set_modules(mp5_modules)
		elif _pistol is Remington870Weapon:
			_pistol.set_modules(shotgun_modules)
			_pistol.sample_remote_action(shotgun_action, delta)
		elif _pistol is AA12Weapon:
			_pistol.set_modules(aa12_modules)
			_pistol.sample_remote_action(aa12_action, delta)
		elif _pistol is SCARLWeapon:
			_pistol.set_modules(rifle_modules)
			_pistol.sample_remote_action(scar_l_action)
		elif _pistol is AK103Weapon:
			_pistol.set_modules(rifle_modules)
			_pistol.sample_remote_action(ak103_action)
		else:
			_pistol.set_modules(rifle_modules if rifle else beretta_modules)
	if _module_menu != null and _module_menu.visible:
		if not show_hands or _module_menu.weapon != _pistol or _is_dead or _restart_input_blocked:
			_module_menu.close()
		else:
			_module_menu.sync_options(_pistol.get_module_mask())
	var was_showing_hands := pistol_mount.visible
	if not show_hands and was_showing_hands:
		if _pistol != null:
			_pistol.release_trigger()
		pistol_mount.reset_aim()
	pistol_mount.visible = show_hands
	if _is_local_player and interaction_crosshair != null:
		interaction_crosshair.visible = not drawn
	if show_hands:
		if _pistol_hands == null:
			_setup_pistol_hands()
		var aiming := _is_aiming_pistol()
		var following_camera := not aiming and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if following_camera:
			var pitch_range := Vector2(-MAX_LOOK_PITCH, MAX_LOOK_PITCH) - Vector2.ONE * _look_pitch
			var camera_delta := pistol_mount.follow_free_aim(delta, pitch_range)
			if not camera_delta.is_zero_approx():
				_apply_look_delta(camera_delta)
		pistol_mount.update_pose(delta, aiming, following_camera, _pistol.get_reload_hand_weight())
	if show_hands or was_showing_hands:
		_apply_camera_pose(_look_pitch)
	if show_hands:
		_pistol.update_view_sight(camera, pistol_mount.inspecting_weapon or pistol_mount.get_pullback() > 0.15)
	if _pistol_hands != null:
		if _pistol_hands.visible != show_hands:
			_pistol_hands.set_drawn(show_hands)
		if show_hands:
			_pistol_hands.follow(_pistol, pistol_mount.get_pullback(), pistol_mount.get_inspection_weight())
	if _body_pistol_aim != null:
		_body_pistol_aim.active = drawn and not long_gun
		_body_pistol_aim.use_beretta_grip = equipped_weapon_kind == PistolWeapon.Kind.PISTOL
		_body_pistol_aim.use_desert_eagle_grip = equipped_weapon_kind == PistolWeapon.Kind.DESERT_EAGLE
		_body_pistol_aim.desert_eagle_walking = _character_animation_player.current_animation == &"pistol/Walk"
		_body_pistol_aim.use_m1911_grip = equipped_weapon_kind == PistolWeapon.Kind.M1911
		_body_ar15_aim.active = drawn and long_gun
		_body_ar15_aim.use_hk416_grip = equipped_weapon_kind == PistolWeapon.Kind.HK416
		var has_support_grip := _body_ar15_aim.use_hk416_grip or (rifle_modules & HK416Model.GRIPS) != 0
		_body_ar15_aim.support_grip_model = _body_rifle_model if rifle and has_support_grip else null
		if equipped_weapon_kind == PistolWeapon.Kind.SCAR_L:
			_body_ar15_aim.support_grip_model = _body_scar_l_model
		elif equipped_weapon_kind == PistolWeapon.Kind.AK103:
			_body_ar15_aim.support_grip_model = _body_ak103_model
		elif equipped_weapon_kind == PistolWeapon.Kind.VECTOR:
			_body_ar15_aim.support_grip_model = _body_vector_model
		elif equipped_weapon_kind == PistolWeapon.Kind.MP5:
			_body_ar15_aim.support_grip_model = _body_mp5_model
		elif equipped_weapon_kind == PistolWeapon.Kind.REMINGTON_870:
			_body_ar15_aim.support_grip_model = _body_shotgun_model
		elif equipped_weapon_kind == PistolWeapon.Kind.AA12:
			_body_ar15_aim.support_grip_model = _body_aa12_model
		if drawn:
			var offset := pistol_mount.get_aim_offset() if show_hands else pistol_aim_offset
			var body_aim := _body_ar15_aim if long_gun else _body_pistol_aim
			body_aim.aim_direction = pistol_mount.get_aim_direction(offset)
			body_aim.pullback = pistol_mount.get_pullback() if show_hands else weapon_pullback


func _setup_body_weapon_aim(attachment: BoneAttachment3D, node_name: StringName) -> PistolBodyAim:
	var aim := PistolBodyAim.new()
	aim.name = node_name
	aim.active = false
	_skeleton.add_child(aim)
	aim.setup(attachment)
	aim.neutral_aim_direction = (_skeleton.global_basis.inverse() * -camera.global_basis.z).normalized()
	return aim


func _update_body_pistol_shadows() -> void:
	if _body_pistol == null:
		return
	var body_layer := PlayerViewLayers.EXTERNAL_BODY if _is_local_player else 1
	for attachment: BoneAttachment3D in [_body_pistol, _body_ar15]:
		for part: GeometryInstance3D in attachment.find_children("*", "GeometryInstance3D", true, false):
			part.layers = body_layer


func _setup_pistol_hands() -> void:
	var body_hands := find_child("CH_Hands", true, false) as MeshInstance3D
	var body_sweater := find_child("CH_Sweater", true, false) as MeshInstance3D
	if _skeleton == null or body_hands == null or body_sweater == null:
		return
	_pistol_hands = PistolHands.new()
	_pistol_hands.name = "PistolHands"
	camera.add_child(_pistol_hands)
	_pistol_hands.setup(_skeleton, body_hands, body_sweater)
	_pistol_hands.set_drawn(false)


func _setup_hand_ik() -> void:
	_right_hand_target = Node3D.new()
	_right_hand_target.name = "RightHandTarget"
	_skeleton.add_child(_right_hand_target)
	_left_hand_target = Node3D.new()
	_left_hand_target.name = "LeftHandTarget"
	_skeleton.add_child(_left_hand_target)

	_right_hand_ik = SkeletonIK3D.new()
	_right_hand_ik.name = "RightHandIK"
	_right_hand_ik.root_bone = &"RightUpperArm"
	_right_hand_ik.tip_bone = &"RightHand"
	_skeleton.add_child(_right_hand_ik)
	_right_hand_ik.target_node = NodePath("../RightHandTarget")

	_left_hand_ik = SkeletonIK3D.new()
	_left_hand_ik.name = "LeftHandIK"
	_left_hand_ik.root_bone = &"LeftUpperArm"
	_left_hand_ik.tip_bone = &"LeftHand"
	_skeleton.add_child(_left_hand_ik)
	_left_hand_ik.target_node = NodePath("../LeftHandTarget")
	_right_hand_ik.start()
	_left_hand_ik.start()


func _setup_crouch_leg_ik() -> void:
	_right_foot_target = Node3D.new()
	_right_foot_target.name = "RightCrouchFootTarget"
	_right_foot_target.top_level = true
	_skeleton.add_child(_right_foot_target)
	_left_foot_target = Node3D.new()
	_left_foot_target.name = "LeftCrouchFootTarget"
	_left_foot_target.top_level = true
	_skeleton.add_child(_left_foot_target)



func _update_hand_ik(furniture: PhysicalFurniture, delta: float) -> void:
	if _right_hand_ik == null or _left_hand_ik == null:
		return
	var right_grip := furniture.hand_grip(true) if furniture != null else null
	var left_grip := furniture.hand_grip(false) if furniture != null else null
	var gripping := right_grip != null and left_grip != null
	_furniture_ik_weight = move_toward(_furniture_ik_weight, 1.0 if gripping else 0.0, delta * 10.0)
	if gripping:
		_right_hand_target.global_transform = _furniture_wrist_pose(right_grip, true)
		_left_hand_target.global_transform = _furniture_wrist_pose(left_grip, false)
	if _furniture_ik_weight > 0.0 and not _safe_carrying and not _is_pistol_drawn():
		_right_hand_ik.set_influence(_furniture_ik_weight)
		_left_hand_ik.set_influence(_furniture_ik_weight)
		return
	var safe_right_hand: bool = _safe_handle != null and _safe_handle.name == "RightHandle"
	var safe_left_hand: bool = _safe_handle != null and _safe_handle.name == "LeftHandle"
	var solo_safe_pull: bool = _safe_carrying and is_instance_valid(_safe_carrier) and _safe_carrier.get_carrier_count() == 1
	if not _safe_carrying or not is_instance_valid(_safe_handle):
		_right_hand_ik.set_influence(0.0)
		_left_hand_ik.set_influence(0.0)
		return

	var right_target_handle: Node3D = _safe_handle
	var left_target_handle: Node3D = _safe_handle
	if solo_safe_pull:
		right_target_handle = _safe_carrier.get_handle(&"RightHandle")
		left_target_handle = _safe_carrier.get_handle(&"LeftHandle")
	_update_hand_target(_right_hand_target, right_target_handle)
	_update_hand_target(_left_hand_target, left_target_handle)
	_right_hand_ik.set_magnet_position(global_position + global_basis.x * 0.35 + Vector3.UP * 1.1)
	_left_hand_ik.set_magnet_position(global_position - global_basis.x * 0.35 + Vector3.UP * 1.1)
	_right_hand_ik.set_influence(1.0 if solo_safe_pull or safe_right_hand else 0.0)
	_left_hand_ik.set_influence(1.0 if solo_safe_pull or safe_left_hand else 0.0)


func _furniture_wrist_pose(grip: Node3D, right_hand: bool) -> Transform3D:
	# The imported rig points its fingers along +Y. The right palm faces -X,
	# and the left palm faces +X. Lay both palms over the prop's local edge.
	var grip_basis := grip.global_basis.orthonormalized()
	var outward := grip_basis.z
	var up := grip_basis.y
	var fingers := (-outward + up * 0.06).normalized()
	var palm := (up + outward * 0.06).normalized()
	var wrist_x := palm if right_hand else -palm
	return Transform3D(Basis(wrist_x, fingers, wrist_x.cross(fingers)), grip.global_position)


func _update_hand_target(target: Node3D, handle: Node3D) -> void:
	if not is_instance_valid(handle):
		return
	var handle_position: Vector3 = handle.global_position
	var toward_player: Vector3 = global_position - handle_position
	toward_player.y = 0.0
	if toward_player.length_squared() < 0.001:
		toward_player = -global_basis.z
	else:
		toward_player = toward_player.normalized()
	var outward_direction: Vector3 = Vector3.ZERO
	if handle.name == &"LeftHandle":
		outward_direction = -handle.global_basis.x
	elif handle.name == &"RightHandle":
		outward_direction = handle.global_basis.x
	target.global_position = (
		handle_position
		+ outward_direction * SAFE_GRIP_OUTWARD_OFFSET
		+ toward_player * SAFE_GRIP_TOWARD_PLAYER_OFFSET
	)
	target.global_basis = Basis.IDENTITY


func _update_arm_animation(delta: float) -> void:
	if _skeleton == null:
		return

	if _hands_occupied:
		_carry_weight = move_toward(_carry_weight, 1.0, delta * 6.0)
	else:
		_carry_weight = move_toward(_carry_weight, 0.0, delta * 7.0)

	if _reach_time > 0.0:
		_reach_time = maxf(0.0, _reach_time - delta)
	_cash_reach_time = maxf(0.0, _cash_reach_time - delta)

	if _taunt_timer > 0.0:
		_taunt_timer = maxf(0.0, _taunt_timer - delta)
		_taunt_weight = move_toward(_taunt_weight, 1.0, delta * TAUNT_BLEND_SPEED_IN)
	else:
		_taunt_weight = move_toward(_taunt_weight, 0.0, delta * TAUNT_BLEND_SPEED_OUT)

	var throw_impulse: float = 0.0
	if _throw_time > 0.0:
		_throw_time = maxf(0.0, _throw_time - delta)
		var progress: float = 1.0 - (_throw_time / THROW_DURATION)
		throw_impulse = sin(progress * PI)

	if _body_pistol != null and _is_pistol_drawn():
		return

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

	# Bring the hands toward the center so both thumbs fit in the first-person view.
	var t_r_upper_pitch: float = 111.0 + rad_to_deg(look_pitch) * 0.85
	var t_r_upper_yaw: float = -28.0
	var t_r_upper_roll: float = -63.0

	# Share the half-turn between the forearm and wrist to show the palms.
	var t_r_lower_pitch: float = -4.8
	var t_r_lower_yaw: float = 88.6
	var t_r_lower_roll: float = 16.1

	var t_r_hand_pitch: float = 21.3
	var t_r_hand_yaw: float = 36.9
	var t_r_hand_roll: float = 19.0

	# Left arm taunt angles (mirrored across sagittal plane)
	var t_l_upper_pitch: float = t_r_upper_pitch
	var t_l_upper_yaw: float = -t_r_upper_yaw
	var t_l_upper_roll: float = -t_r_upper_roll

	var t_l_lower_pitch: float = t_r_lower_pitch
	var t_l_lower_yaw: float = -t_r_lower_yaw
	var t_l_lower_roll: float = -t_r_lower_roll

	var t_l_hand_pitch: float = t_r_hand_pitch
	var t_l_hand_yaw: float = -t_r_hand_yaw
	var t_l_hand_roll: float = -t_r_hand_roll

	var carry_pose_weight: float = 1.0 if _safe_carrying else _carry_weight
	var arm_blend: float = clampf(maxf(carry_pose_weight, reach_impulse * 0.75) + throw_impulse, 0.0, 1.0)
	var safe_right_hand: bool = _safe_handle != null and _safe_handle.name == "RightHandle"
	var safe_left_hand: bool = _safe_handle != null and _safe_handle.name == "LeftHandle"
	var solo_safe_pull: bool = _safe_carrying and is_instance_valid(_safe_carrier) and _safe_carrier.get_carrier_count() == 1
	var right_blend: float = 0.0 if _safe_carrying else arm_blend
	var left_blend: float = 0.0 if _safe_carrying else arm_blend
	# Brief right-hand acknowledgement; the left arm never enters a cash carry pose.
	if _cash_reach_time > 0.0 and not _safe_carrying:
		right_blend = maxf(right_blend, sin((1.0 - _cash_reach_time / 0.35) * PI) * 0.55)

	var do_right_taunt: bool = _taunt_weight > 0.001 and (taunt_hand == TauntHand.RIGHT or taunt_hand == TauntHand.BOTH) and not (_safe_carrying and (safe_right_hand or solo_safe_pull))
	var do_left_taunt: bool = _taunt_weight > 0.001 and (taunt_hand == TauntHand.LEFT or taunt_hand == TauntHand.BOTH) and not (_safe_carrying and (safe_left_hand or solo_safe_pull))

	# Blend right arm rotations
	var final_r_upper_rot: Vector3
	var final_r_lower_rot: Vector3
	var final_r_hand_rot: Vector3
	var eff_right_blend: float = right_blend

	if do_right_taunt:
		eff_right_blend = maxf(right_blend, _taunt_weight)
		final_r_upper_rot = Vector3(
			deg_to_rad(lerpf(r_upper_pitch, t_r_upper_pitch, _taunt_weight)),
			deg_to_rad(lerpf(r_upper_yaw, t_r_upper_yaw, _taunt_weight)),
			deg_to_rad(lerpf(r_upper_roll, t_r_upper_roll, _taunt_weight))
		)
		final_r_lower_rot = Vector3(
			deg_to_rad(lerpf(r_lower_pitch, t_r_lower_pitch, _taunt_weight)),
			deg_to_rad(lerpf(r_lower_yaw, t_r_lower_yaw, _taunt_weight)),
			deg_to_rad(lerpf(r_lower_roll, t_r_lower_roll, _taunt_weight))
		)
		final_r_hand_rot = Vector3(
			deg_to_rad(lerpf(r_hand_pitch, t_r_hand_pitch, _taunt_weight)),
			deg_to_rad(lerpf(r_hand_yaw, t_r_hand_yaw, _taunt_weight)),
			deg_to_rad(lerpf(r_hand_roll, t_r_hand_roll, _taunt_weight))
		)
	else:
		final_r_upper_rot = Vector3(deg_to_rad(r_upper_pitch), deg_to_rad(r_upper_yaw), deg_to_rad(r_upper_roll))
		final_r_lower_rot = Vector3(deg_to_rad(r_lower_pitch), deg_to_rad(r_lower_yaw), deg_to_rad(r_lower_roll))
		final_r_hand_rot = Vector3(deg_to_rad(r_hand_pitch), deg_to_rad(r_hand_yaw), deg_to_rad(r_hand_roll))

	_set_bone_rotation(_bone_right_upper, final_r_upper_rot, eff_right_blend)
	_set_bone_rotation(_bone_right_lower, final_r_lower_rot, eff_right_blend)
	_set_bone_rotation(_bone_right_hand, final_r_hand_rot, eff_right_blend)

	# Blend left arm rotations
	var final_l_upper_rot: Vector3
	var final_l_lower_rot: Vector3
	var final_l_hand_rot: Vector3
	var eff_left_blend: float = left_blend

	if do_left_taunt:
		eff_left_blend = maxf(left_blend, _taunt_weight)
		final_l_upper_rot = Vector3(
			deg_to_rad(lerpf(l_upper_pitch, t_l_upper_pitch, _taunt_weight)),
			deg_to_rad(lerpf(l_upper_yaw, t_l_upper_yaw, _taunt_weight)),
			deg_to_rad(lerpf(l_upper_roll, t_l_upper_roll, _taunt_weight))
		)
		final_l_lower_rot = Vector3(
			deg_to_rad(lerpf(l_lower_pitch, t_l_lower_pitch, _taunt_weight)),
			deg_to_rad(lerpf(l_lower_yaw, t_l_lower_yaw, _taunt_weight)),
			deg_to_rad(lerpf(l_lower_roll, t_l_lower_roll, _taunt_weight))
		)
		final_l_hand_rot = Vector3(
			deg_to_rad(lerpf(l_hand_pitch, t_l_hand_pitch, _taunt_weight)),
			deg_to_rad(lerpf(l_hand_yaw, t_l_hand_yaw, _taunt_weight)),
			deg_to_rad(lerpf(l_hand_roll, t_l_hand_roll, _taunt_weight))
		)
	else:
		final_l_upper_rot = Vector3(deg_to_rad(l_upper_pitch), deg_to_rad(l_upper_yaw), deg_to_rad(l_upper_roll))
		final_l_lower_rot = Vector3(deg_to_rad(l_lower_pitch), deg_to_rad(l_lower_yaw), deg_to_rad(l_lower_roll))
		final_l_hand_rot = Vector3(deg_to_rad(l_hand_pitch), deg_to_rad(l_hand_yaw), deg_to_rad(l_hand_roll))

	_set_bone_rotation(_bone_left_upper, final_l_upper_rot, eff_left_blend)
	_set_bone_rotation(_bone_left_lower, final_l_lower_rot, eff_left_blend)
	_set_bone_rotation(_bone_left_hand, final_l_hand_rot, eff_left_blend)

	var grip_blend: float = clampf(carry_pose_weight - throw_impulse * 0.8, 0.0, 1.0)
	for index: int in range(_finger_bones.size()):
		var bone_idx: int = _finger_bones[index]
		if bone_idx < 0:
			continue
		var is_right_finger: bool = index < 15
		var finger_idx_in_hand: int = index % 15
		if _furniture_ik_weight > 0.0 and not _safe_carrying:
			var joint := finger_idx_in_hand % 3
			var curl := FURNITURE_FINGER_CURL[joint]
			if finger_idx_in_hand < 3:
				# Bring the thumb across the lip rather than into the palm.
				curl = Vector3(19.0, 24.0, 12.0)[joint]
			_set_finger_bone_rotation(bone_idx, Vector3(deg_to_rad(-curl), 0, 0), _furniture_ik_weight)
			continue
		var hand_taunting: bool = do_right_taunt if is_right_finger else do_left_taunt

		if hand_taunting and _taunt_weight > 0.001:
			var taunt_rot: Vector3 = TAUNT_FINGER_ROTATIONS[finger_idx_in_hand]
			if not is_right_finger:
				taunt_rot.y = -taunt_rot.y
				taunt_rot.z = -taunt_rot.z
			var normal_curl: float = deg_to_rad(FINGER_CURLS[index % FINGER_CURLS.size()] * 78.0 * grip_blend)
			var normal_rot := Vector3(normal_curl, 0.0, 0.0)
			var blended_rot: Vector3 = normal_rot.lerp(taunt_rot, _taunt_weight)
			var finger_weight: float = maxf(grip_blend, _taunt_weight)
			_set_finger_bone_rotation(bone_idx, blended_rot, finger_weight)
		else:
			var hand_grip: float = grip_blend
			if _safe_carrying:
				hand_grip = grip_blend if solo_safe_pull or (is_right_finger and safe_right_hand) or (not is_right_finger and safe_left_hand) else 0.0
			if hand_grip > 0.0:
				var curl: float = deg_to_rad(FINGER_CURLS[index % FINGER_CURLS.size()] * 78.0 * hand_grip)
				_set_finger_bone_rotation(bone_idx, Vector3(curl, 0.0, 0.0), hand_grip)


func _set_finger_bone_rotation(bone_idx: int, local_euler: Vector3, weight: float) -> void:
	if bone_idx < 0:
		return
	var rest_q := _skeleton.get_bone_rest(bone_idx).basis.get_rotation_quaternion()
	var local_q := Basis.from_euler(local_euler).get_rotation_quaternion()
	var target_q := rest_q * local_q
	var animation_q := _skeleton.get_bone_pose_rotation(bone_idx)
	_skeleton.set_bone_pose_rotation(bone_idx, animation_q.slerp(target_q, weight))


func _set_bone_rotation(bone_idx: int, target_euler: Vector3, weight: float) -> void:
	if bone_idx < 0:
		return
	var target_q := Basis.from_euler(target_euler).get_rotation_quaternion()
	var animation_q := _skeleton.get_bone_pose_rotation(bone_idx)
	_skeleton.set_bone_pose_rotation(bone_idx, animation_q.slerp(target_q, weight))


func _update_head_visibility() -> void:
	const HEAD_MESH_NAMES: Array[StringName] = [&"CH_Head", &"CH_Eyes", &"CH_Hair", &"CH_Cap"]
	var body_layer := PlayerViewLayers.EXTERNAL_BODY if _is_local_player else 1
	for mesh_name: StringName in HEAD_MESH_NAMES:
		var node: Node = find_child(String(mesh_name), true, false)
		if node is GeometryInstance3D:
			(node as GeometryInstance3D).layers = body_layer
			(node as GeometryInstance3D).visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not _is_local_player:
		return
	var world := _network_world()
	if world != null and world.is_waiting_for_session_choice() and not event.is_action_pressed("ui_cancel"):
		return
	var has_drawn_pistol := _is_pistol_drawn() and _pistol != null
	var rifle := _pistol as AR15Weapon if has_drawn_pistol else null
	if _module_menu != null and _module_menu.visible:
		return
	if event.is_action_pressed("weapon_modules") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if has_drawn_pistol and not _is_dead and not _restart_input_blocked:
			_pistol.release_trigger()
			if _module_menu == null:
				_module_menu = preload("res://scenes/ui/weapon_modules.tscn").instantiate() as WeaponModulesMenu
				add_child(_module_menu)
				_module_menu.module_selected.connect(_request_weapon_module)
				_module_menu.visibility_changed.connect(func(): pistol_mount.inspecting_weapon = _module_menu.visible)
			var hud := get_parent().get_node_or_null("HUD") as CanvasLayer
			_module_menu.open(_pistol, camera, hud)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		var settings_menu := get_node_or_null("/root/SettingsMenu")
		if settings_menu != null:
			settings_menu.toggle_settings()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif _is_dead or _restart_input_blocked:
		return
	elif not event.is_echo() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("quick_rifle"):
		_request_quick_slot(1)
	elif not event.is_echo() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("quick_pistol"):
		_request_quick_slot(2)
	elif has_drawn_pistol and _pistol is VectorWeapon and not event.is_echo() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("drop_weapon"):
		_request_drop_weapon()
	elif not event.is_echo() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("quick_grenade"):
		show_interaction_message("Grenade slot empty")
	elif not event.is_echo() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("quick_smoke"):
		_request_quick_slot(4)
	elif event is InputEventMouseButton and event.pressed:
		if _is_fire_click(event):
			var settings_menu := get_node_or_null("/root/SettingsMenu")
			if settings_menu != null and settings_menu.visible:
				return
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				_handle_captured_fire_press()
	elif event is InputEventMouseButton and not event.pressed and _is_fire_click(event):
		_handle_fire_release()
	elif event.is_action_pressed("reset_position"):
		if has_drawn_pistol:
			_pistol.reload()
		else:
			_request_reset()
	elif event.is_action_pressed("interact") and not event.is_echo():
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_request_interaction(event is InputEventKey and event.shift_pressed)
	elif event.is_action_pressed("shoot"):
		if has_drawn_pistol:
			_pistol.pull_trigger()
	elif event.is_action_released("shoot"):
		if _pistol != null:
			_pistol.release_trigger()
	elif event.is_action_pressed("reload"):
		if has_drawn_pistol:
			_pistol.reload()
	elif event.is_action_pressed("taunt") and not event.is_echo():
		var game_settings := get_node_or_null("/root/GameSettings")
		if game_settings != null and game_settings.taunt_hands >= 3:
			_request_taunt()
		elif rifle != null and rifle.is_active():
			show_interaction_message("AUTO" if rifle.toggle_automatic() else "SEMI")
		elif not has_drawn_pistol:
			_request_taunt()
	elif event.is_action_pressed("toggle_fire_mode") and not event.is_echo():
		if rifle != null and rifle.is_active():
			show_interaction_message("AUTO" if rifle.toggle_automatic() else "SEMI")
	elif event.is_action_released("taunt") or event.is_action_released("toggle_fire_mode"):
		if taunt_mode == TauntTriggerMode.HOLD:
			_request_cancel_taunt()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var look_delta: Vector2 = -event.relative * mouse_sensitivity
		if has_drawn_pistol:
			look_delta = pistol_mount.apply_look(look_delta, _is_aiming_pistol())
		_apply_look_delta(look_delta)


func _apply_look_delta(look_delta: Vector2) -> void:
	var previous_pitch := _look_pitch
	_look_yaw = wrapf(_look_yaw + look_delta.x, -PI, PI)
	_look_pitch = clampf(_look_pitch + look_delta.y, -MAX_LOOK_PITCH, MAX_LOOK_PITCH)
	if pistol_mount != null and pistol_mount.visible:
		pistol_mount.record_camera_turn(Vector2(look_delta.x, _look_pitch - previous_pitch))
	# Local look prediction keeps mouse input responsive; the host remains authoritative.
	rotation.y = _look_yaw
	_apply_camera_pose(_look_pitch)


func _apply_camera_pose(pitch: float) -> void:
	var look_basis := Basis.from_euler(Vector3(pitch, _spawn_camera_rotation.y, _spawn_camera_rotation.z))
	if _is_local_player and pistol_mount != null and pistol_mount.visible and is_instance_valid(_pistol):
		look_basis *= _pistol.motion.get_camera_recoil_basis()
	camera.basis = look_basis


func _is_pistol_drawn() -> bool:
	if not multiplayer.is_server():
		return pistol_drawn
	return is_instance_valid(_pistol) and _pistol.is_active() and not _is_dead and not _safe_carrying and not _hands_occupied and not is_instance_valid(_packing_station) and _cash_reach_time <= 0.0


func _is_aiming_pistol() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed(&"aim") \
		and (not is_instance_valid(_pistol) or _pistol.can_enter_ads())


func _is_fire_click(event: InputEventMouseButton) -> bool:
	return event.button_index == MOUSE_BUTTON_LEFT


func _handle_captured_fire_press() -> void:
	if _is_pistol_drawn() and _pistol != null:
		_pistol.pull_trigger()
	else:
		_request_throw()


func _handle_fire_release() -> void:
	if _pistol != null:
		_pistol.release_trigger()


func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	if _is_local_player:
		_collect_and_submit_input()
		if loot_carrier != null:
			var can_charge := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _restart_input_blocked
			loot_carrier.update_duffel_throw(delta, Input.is_action_pressed(&"throw_duffel"), can_charge)
	if multiplayer.is_server():
		_simulate_server_movement(delta)
		_update_cash_packing(delta)
	elif _is_local_player:
		_update_interaction_prompt()
	if _is_local_player and is_instance_valid(_pistol) and _is_pistol_drawn():
		_pistol.motion.sample_movement(global_position, not multiplayer.is_server() or is_on_floor(), delta)
		pistol_mount.sample_obstruction()


func _collect_and_submit_input() -> void:
	if _restart_input_blocked:
		if not Input.is_anything_pressed():
			_restart_input_blocked = false
		else:
			var world := _network_world()
			if world != null and _is_network_active():
				world.submit_player_input(Vector2.ZERO, false, false, _look_yaw, _look_pitch)
			else:
				set_server_input(Vector2.ZERO, false, false, _look_yaw, _look_pitch)
			return
	var movement: Vector2 = Vector2.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		movement = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var aim_offset := pistol_mount.get_aim_offset() if pistol_mount != null and _is_pistol_drawn() else Vector2.ZERO
	var pullback := pistol_mount.get_pullback() if pistol_mount != null and _is_pistol_drawn() else 0.0
	var modules_open := _module_menu != null and _module_menu.visible
	var crouching: bool = is_crouching if modules_open else Input.is_action_pressed("crouch")
	var jumping := Input.is_action_pressed("jump") and not modules_open
	var interacting: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed("interact")
	var network_world: NetworkWorld = _network_world()
	if network_world != null and _is_network_active():
		network_world.submit_player_input(
			movement, Input.is_action_pressed("sprint"), jumping,
			_look_yaw, _look_pitch, aim_offset, crouching, interacting, pullback
		)
	else:
		set_server_input(
			movement, Input.is_action_pressed("sprint"), jumping,
			_look_yaw, _look_pitch, aim_offset, crouching, interacting, pullback
		)


func set_server_input(
	movement: Vector2, sprinting: bool, jumping: bool, yaw: float, pitch: float,
	aim_offset: Vector2 = Vector2.ZERO, crouching: bool = false, interacting: bool = false, pullback: float = 0.0
) -> void:
	if not multiplayer.is_server():
		return
	_server_movement = movement.limit_length(1.0)
	_server_sprinting = sprinting
	_server_jumping = jumping
	_server_crouching = crouching
	_server_interacting = interacting
	_packing_input_ms = Time.get_ticks_msec()
	rotation.y = yaw
	_apply_camera_pose(pitch)
	pistol_aim_offset = pistol_mount.clamp_aim_offset(aim_offset) if pistol_mount != null and _is_pistol_drawn() else Vector2.ZERO
	weapon_pullback = clampf(pullback, 0.0, 1.0) if _is_pistol_drawn() and is_finite(pullback) else 0.0


func _simulate_server_movement(delta: float) -> void:
	if _is_dead:
		return
	if not is_on_floor():
		velocity += get_gravity() * delta

	_update_authoritative_crouch()
	var furniture := _held_furniture()
	var direction: Vector3 = global_basis * Vector3(_server_movement.x, 0.0, _server_movement.y)
	if _server_jumping and not _server_jump_was_pressed and is_on_floor() and not is_crouching and furniture == null:
		velocity.y = jump_speed
	_server_jump_was_pressed = _server_jumping

	var is_sprinting: bool = (
		_server_sprinting and not is_crouching and furniture == null and direction.length_squared() > 0.01
	)
	var speed := crouch_speed if is_crouching else (sprint_speed if is_sprinting else walk_speed)
	if _safe_carrying:
		speed = minf(speed, 1.5)
	velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
	if furniture != null:
		velocity = furniture.limit_actor_motion(self, velocity, delta)
	move_and_slide()
	# Contact recovery can briefly change requested velocity while the player is blocked.
	var travel := get_real_velocity()
	_locomotion_velocity = _locomotion_velocity.lerp(Vector2(travel.x, travel.z), 1.0 - exp(-30.0 * delta))
	var movement_threshold := 0.16 if locomotion_animation == &"Idle_loop" else 0.10
	var is_moving := _locomotion_velocity.length_squared() > movement_threshold * movement_threshold
	var sprinting := is_sprinting and is_moving
	_time_since_sprint = 0.0 if sprinting else _time_since_sprint + delta
	if _pistol is HK416Weapon:
		(_pistol as HK416Weapon).time_since_sprint = _time_since_sprint
	locomotion_animation = &"Run_loop" if sprinting else (&"Walk_loop" if is_moving else &"Idle_loop")
	if _is_local_player:
		_update_interaction_prompt()

	if global_position.y < -5.0:
		server_reset_to_spawn()


func _update_authoritative_crouch() -> void:
	var wants_crouch: bool = _server_crouching and not _safe_carrying and _held_furniture() == null
	if wants_crouch:
		_set_crouching(true)
	elif is_crouching and _has_standing_clearance():
		_set_crouching(false)


func can_pack_cash(station: CashPackingStation) -> bool:
	if _is_dead or _safe_carrying or loot_carrier == null or loot_carrier.has_load():
		return false
	if not _server_interacting or Time.get_ticks_msec() - _packing_input_ms > CashPackingStation.INPUT_TIMEOUT_MS:
		return false
	if camera.global_position.distance_to(station.global_position + Vector3.UP) > 2.5:
		return false
	interaction_ray.force_raycast_update()
	return interaction_ray.get_collider() == station


func _update_cash_packing(delta: float) -> void:
	interaction_ray.force_raycast_update()
	var target := interaction_ray.get_collider() as CashPackingStation
	if is_instance_valid(_packing_station) and (_packing_station != target or not can_pack_cash(_packing_station)):
		_packing_station.cancel_for(self)
		_packing_station = null
	if target != null and can_pack_cash(target) and target.work(self, delta):
		_packing_station = null if target.sealed else target
		if _pistol != null:
			_pistol.release_trigger()


func _set_crouching(crouching: bool) -> void:
	if is_crouching == crouching:
		return
	is_crouching = crouching
	var capsule := _collision_shape().shape as CapsuleShape3D
	if capsule == null:
		return
	capsule.height = CROUCH_HEIGHT if crouching else STANDING_HEIGHT
	_collision_shape().position.y = capsule.height * 0.5


func _has_standing_clearance() -> bool:
	var capsule := _collision_shape().shape as CapsuleShape3D
	var headroom_shape := BoxShape3D.new()
	var added_height: float = STANDING_HEIGHT - CROUCH_HEIGHT
	headroom_shape.size = Vector3(capsule.radius * 1.8, added_height, capsule.radius * 1.8)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = headroom_shape
	query.transform = global_transform.translated_local(Vector3.UP * (CROUCH_HEIGHT + added_height * 0.5))
	query.margin = 0.001
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _update_crouch_presentation(delta: float) -> void:
	_crouch_blend = move_toward(
		_crouch_blend, 1.0 if is_crouching else 0.0, CROUCH_TRANSITION_SPEED * delta
	)
	_crouch_weight = smoothstep(0.0, 1.0, _crouch_blend)
	# Camera, body and carried duffel share the same eased crouch phase.
	camera.position.y = lerpf(STANDING_CAMERA_Y, CROUCH_CAMERA_Y, _crouch_weight)
	if _damage_hitboxes != null:
		_damage_hitboxes.position = _standing_hitbox_position + Vector3.DOWN * CROUCH_HIP_DROP * _crouch_weight
	if _duffel_mount != null:
		_duffel_mount.position.y = _duffel_standing_y - CROUCH_HIP_DROP * _crouch_weight
	if _skeleton == null:
		return
	if _crouch_weight <= 0.0:
		return
	_update_crouch_foot_target(_right_foot_target, _bone_right_foot)
	_update_crouch_foot_target(_left_foot_target, _bone_left_foot)
	_apply_crouch_bone_position(_bone_hips, Vector3.DOWN * CROUCH_HIP_DROP, _crouch_weight)
	_solve_crouch_leg(_bone_right_upper_leg, _bone_right_lower_leg, _bone_right_foot, _right_foot_target)
	_solve_crouch_leg(_bone_left_upper_leg, _bone_left_lower_leg, _bone_left_foot, _left_foot_target)


func _solve_crouch_leg(upper_idx: int, lower_idx: int, foot_idx: int, target: Node3D) -> void:
	# A two-bone triangle has a unique forward knee plane. FABRIK's unconstrained
	# chain can choose the opposite bend when an animated stride crosses its pole.
	var upper: Transform3D = _skeleton.get_bone_global_pose(upper_idx)
	var lower: Transform3D = _skeleton.get_bone_global_pose(lower_idx)
	var foot: Transform3D = _skeleton.get_bone_global_pose(foot_idx)
	var goal: Transform3D = _skeleton.global_transform.affine_inverse() * target.global_transform
	var thigh_length: float = upper.origin.distance_to(lower.origin)
	var shin_length: float = lower.origin.distance_to(foot.origin)
	var axis: Vector3 = (goal.origin - upper.origin).normalized()
	var distance: float = clampf(upper.origin.distance_to(goal.origin), absf(thigh_length - shin_length) + 0.0001, thigh_length + shin_length - 0.0001)
	var forward: Vector3 = _skeleton.global_basis.inverse() * -global_basis.z
	var pole: Vector3 = (forward - axis * forward.dot(axis)).normalized()
	var along: float = (thigh_length * thigh_length - shin_length * shin_length + distance * distance) / (2.0 * distance)
	var height: float = sqrt(maxf(0.0, thigh_length * thigh_length - along * along))
	var knee: Vector3 = upper.origin + axis * along + pole * height
	upper.basis = Basis(Quaternion((lower.origin - upper.origin).normalized(), (knee - upper.origin).normalized())) * upper.basis
	_skeleton.set_bone_global_pose(upper_idx, upper)
	lower = _skeleton.get_bone_global_pose(lower_idx)
	foot = _skeleton.get_bone_global_pose(foot_idx)
	var endpoint: Vector3 = upper.origin + axis * distance
	lower.basis = Basis(Quaternion((foot.origin - lower.origin).normalized(), (endpoint - lower.origin).normalized())) * lower.basis
	_skeleton.set_bone_global_pose(lower_idx, lower)
	foot = _skeleton.get_bone_global_pose(foot_idx)
	foot.basis = goal.basis
	_skeleton.set_bone_global_pose(foot_idx, foot)


func _update_crouch_foot_target(target: Node3D, bone_idx: int) -> void:
	if target == null or bone_idx < 0:
		return
	var foot_pose: Transform3D = _skeleton.get_bone_global_pose(bone_idx)
	target.global_transform = _skeleton.global_transform * foot_pose


func _apply_crouch_bone_position(bone_idx: int, offset: Vector3, weight: float) -> void:
	if bone_idx < 0:
		return
	var animation_position: Vector3 = _skeleton.get_bone_pose_position(bone_idx)
	_skeleton.set_bone_pose_position(bone_idx, animation_position + offset * weight)


func _update_interaction_prompt() -> void:
	var target: Node3D = interaction_ray.get_collider() as Node3D
	var prompt: String = ""
	if is_instance_valid(_dragged_corpse):
		prompt = "E — Release body"
	if _interaction_message_time > 0.0:
		prompt = _interaction_message
	if loot_carrier != null:
		if prompt.is_empty():
			prompt = loot_carrier.get_prompt(target, _held_furniture())
	if prompt.is_empty() and target != null and target.has_method("get_prompt"):
		prompt = target.call("get_prompt") as String
	if prompt.is_empty() and target != null and target.has_method("interact"):
		prompt = "Press E to interact"
	interaction_prompt.text = prompt
	interaction_prompt.visible = not prompt.is_empty() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _update_locomotion_animation() -> void:
	if _is_dead:
		return
	var animation_name := locomotion_animation
	var playback_speed := sprint_animation_speed if animation_name == &"Run_loop" else 1.0
	# Some approved CoolGuy exports only contain Idle/Walk. Retiming Walk is
	# intentional until a dedicated Run clip is present; don't freeze locomotion.
	if animation_name == &"Run_loop" and _resolve_animation_name(animation_name) == StringName():
		animation_name = &"Walk_loop"
		playback_speed = sprint_speed / maxf(walk_speed, 0.01)
	if is_crouching and animation_name == &"Walk_loop":
		playback_speed *= crouch_speed / maxf(walk_speed, 0.01)
	if _body_pistol != null and _is_pistol_drawn():
		if animation_name == &"Run_loop":
			playback_speed *= sprint_speed / maxf(walk_speed, 0.01)
		if equipped_weapon_kind == PistolWeapon.Kind.MP5:
			animation_name = &"mp5/Idle" if animation_name == &"Idle_loop" else &"mp5/Walk"
		elif equipped_weapon_kind == PistolWeapon.Kind.VECTOR:
			animation_name = &"vector/Idle" if animation_name == &"Idle_loop" else &"vector/Walk"
		elif equipped_weapon_kind == PistolWeapon.Kind.REMINGTON_870:
			animation_name = &"remington_870/Idle" if animation_name == &"Idle_loop" else &"remington_870/Walk"
		elif PistolWeapon.uses_long_gun_pose(equipped_weapon_kind):
			animation_name = &"ar15/Idle" if animation_name == &"Idle_loop" else &"ar15/Walk"
		elif equipped_weapon_kind == PistolWeapon.Kind.DESERT_EAGLE and animation_name == &"Idle_loop":
			animation_name = &"desert_eagle/Idle"
		else:
			animation_name = &"pistol/Idle" if animation_name == &"Idle_loop" else &"pistol/Walk"
	_play_character_animation(animation_name, playback_speed)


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
	elif requested_name == &"Run_loop":
		aliases = [&"Run", &"run_loop", &"run"]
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


func _request_interaction(alternate: bool = false) -> void:
	interaction_ray.force_raycast_update()
	var target: Node3D = interaction_ray.get_collider() as Node3D
	var network_world: NetworkWorld = _network_world()
	if network_world != null and _is_network_active():
		network_world.request_interaction(target)
		return
	server_interact(target, alternate)


func server_interact(target: Node3D, alternate: bool = false) -> void:
	if not multiplayer.is_server():
		return
	if is_instance_valid(_dragged_corpse):
		_dragged_corpse.stop_drag()
		return
	var held := loot_carrier.held_loot if loot_carrier != null else null
	if held is PhysicalFurniture:
		loot_carrier.drop()
		return
	if target != null and not _is_valid_interaction_target(target):
		return
	if _safe_carrier != null:
		_safe_carrier.release_carrier(self)
		return
	if loot_carrier != null and (held != null or target is CarryableLoot):
		_reach_time = REACH_DURATION
		interaction_requested.emit(target)
		loot_carrier.try_interact(target)
		return
	if target != null and target.has_method("interact"):
		if not target is LooseCashPickup:
			_reach_time = REACH_DURATION
		interaction_requested.emit(target)
		if alternate and target is AuirelAmbientActor and target.role == &"dealer":
			target.interact(self, 4)
		else:
			target.call("interact", self)


func equip_pistol(weapon: PistolWeapon, animate_switch: bool = false) -> bool:
	if not multiplayer.is_server() or _is_dead or not is_instance_valid(weapon):
		return false
	if pistol_mount == null or _owned_weapons.has(weapon.kind):
		return false
	_owned_weapons[weapon.kind] = weapon
	weapon_inventory_mask |= 1 << weapon.kind
	weapon.hit_confirmed.connect(_on_pistol_hit)
	weapon.shot_fired.connect(weapon_shot.emit)
	if animate_switch and is_instance_valid(_pistol) and _pistol.has_animated_stow():
		_select_weapon(weapon)
	else:
		_draw_weapon(weapon)
	if weapon.kind == PistolWeapon.Kind.PISTOL:
		pistol_equipped.emit()
	show_interaction_message(("%s  ·  [T] Модули" if weapon.get_available_modules() else "%s equipped") % weapon.display_name)
	return true


func _holster_weapon() -> void:
	if not is_instance_valid(_pistol):
		return
	if _pistol.stowed.is_connected(_finish_weapon_stow):
		_pistol.stowed.disconnect(_finish_weapon_stow)
	_weapon_after_stow = null
	var state := _pistol.capture_travel_state()
	_pistol.hide()
	pistol_mount.restore_weapon_shadows()
	_pistol.deactivate()
	_pistol.restore_travel_state(state)
	_pistol = null


func _draw_weapon(weapon: PistolWeapon, saved: PistolWeapon.TravelState = null) -> void:
	if weapon == _pistol:
		return
	_holster_weapon()
	pistol_mount.mount_weapon(weapon)
	weapon.activate(self)
	if saved != null:
		weapon.restore_travel_state(saved)
	if weapon is HK416Weapon:
		(weapon as HK416Weapon).time_since_sprint = _time_since_sprint
	_pistol = weapon
	equipped_weapon_kind = weapon.kind
	_update_pistol_presentation(0.0)


func _select_weapon(weapon: PistolWeapon) -> void:
	if weapon == _pistol:
		if is_instance_valid(_weapon_after_stow):
			_weapon_after_stow = weapon
		return
	if is_instance_valid(_pistol) and _pistol.has_animated_stow() and _is_pistol_drawn():
		_weapon_after_stow = weapon
		if not _pistol.stowed.is_connected(_finish_weapon_stow):
			_pistol.stowed.connect(_finish_weapon_stow, CONNECT_ONE_SHOT)
			_pistol.begin_stow()
		return
	_draw_weapon(weapon, weapon.capture_travel_state())


func _finish_weapon_stow() -> void:
	var weapon := _weapon_after_stow
	_weapon_after_stow = null
	if _is_dead:
		return
	if is_instance_valid(weapon) and weapon != _pistol and _owned_weapons.get(weapon.kind) == weapon:
		_draw_weapon(weapon, weapon.capture_travel_state())
	elif is_instance_valid(_pistol):
		_pistol.resume_from_stow()


func _request_weapon_module(flag: int, enabled: bool) -> void:
	if _pistol == null or not (_pistol.get_available_modules() & flag):
		return
	var world := _network_world()
	if world != null and _is_network_active():
		world.request_weapon_module(_pistol.kind, flag, enabled)
	else:
		server_set_weapon_module(flag, enabled)


func server_set_weapon_module(flag: int, enabled: bool) -> void:
	if not multiplayer.is_server() or not _is_pistol_drawn() or _restart_input_blocked:
		return
	if flag <= 0 or (flag & (flag - 1)) != 0 or not (flag & _pistol.get_available_modules()):
		return
	var mask := _pistol.get_module_mask()
	if enabled:
		for slot: int in [HK416Model.OPTICS, HK416Model.MUZZLES, HK416Model.GRIPS, HK416Model.SIDE_MODULES]:
			if flag & slot:
				mask &= ~slot
				break
	_pistol.set_modules(mask | flag if enabled else mask & ~flag)
	if _pistol is HK416Weapon:
		rifle_modules = _pistol.get_module_mask()
		if _body_rifle_model != null:
			_body_rifle_model.set_modules(rifle_modules)
	elif _pistol is VectorWeapon:
		vector_modules = _pistol.get_module_mask()
		if _body_vector_model != null:
			_body_vector_model.set_modules(vector_modules)
	elif _pistol is MP5Weapon:
		mp5_modules = _pistol.get_module_mask()
		if _body_mp5_model != null:
			_body_mp5_model.set_modules(mp5_modules)
	elif _pistol is Remington870Weapon:
		shotgun_modules = _pistol.get_module_mask()
		if _body_shotgun_model != null:
			_body_shotgun_model.set_modules(shotgun_modules)
	elif _pistol is AA12Weapon:
		aa12_modules = _pistol.get_module_mask()
		if _body_aa12_model != null:
			_body_aa12_model.set_modules(aa12_modules)
	elif _pistol is BerettaWeapon:
		beretta_modules = _pistol.get_module_mask()
		if _body_original_pistol != null:
			_body_original_pistol.set_modules(beretta_modules)
	elif _pistol is M1911Weapon:
		m1911_modules = _pistol.get_module_mask()
		if _body_m1911 != null:
			_body_m1911.set_modules(m1911_modules)


func _request_quick_slot(slot: int) -> void:
	var world := _network_world()
	if world != null and _is_network_active():
		world.request_quick_slot(slot)
	else:
		server_select_quick_slot(slot)


func _request_drop_weapon() -> void:
	var world := _network_world()
	if world != null and _is_network_active():
		world.request_drop_weapon()
	else:
		server_drop_weapon()


func server_drop_weapon() -> void:
	if not multiplayer.is_server() or not _is_pistol_drawn() or _restart_input_blocked:
		return
	var vector := _pistol as VectorWeapon
	if vector == null or not is_instance_valid(vector.pickup):
		return
	var start := global_position + Vector3.UP * 0.38
	var ahead := start - global_basis.z.normalized() * 0.95
	var space := get_world_3d().direct_space_state
	var mask := 1 | CarryableLoot.PHYSICS_LAYER
	var reach := PhysicsRayQueryParameters3D.create(start, ahead, mask, [get_rid()])
	if not space.intersect_ray(reach).is_empty():
		return
	var down := PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 1.5, mask, [get_rid()])
	var floor_hit := space.intersect_ray(down)
	if floor_hit.is_empty() or (floor_hit["normal"] as Vector3).y < 0.65:
		return
	var floor_point := floor_hit["position"] as Vector3
	var yaw := Basis(Vector3.UP, rotation.y)
	var placement := Transform3D(yaw * Basis(Vector3.RIGHT, PI * 0.5), floor_point + Vector3.UP * 0.042)
	var extension := vector.model.stock_muzzle_position.z - vector.model.muzzle.position.z
	var body := BoxShape3D.new()
	body.size = Vector3(0.71 + extension, 0.065, 0.25)
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = body
	clearance.transform = Transform3D(yaw, placement.origin + yaw * Vector3(-extension * 0.5, 0, 0))
	clearance.collision_mask = mask
	clearance.exclude = [get_rid()]
	if not space.intersect_shape(clearance, 1).is_empty():
		return
	vector.pickup.drop_to(self, placement)


func server_select_quick_slot(slot: int) -> void:
	if not multiplayer.is_server() or _is_dead or _restart_input_blocked:
		return
	if slot == 4:
		_use_inventory_smoke()
		return
	if slot != 1 and slot != 2:
		return
	var order := PistolWeapon.PRIMARY_ORDER if slot == 1 else PistolWeapon.SIDEARM_ORDER
	var start := order.find(equipped_weapon_kind) + 1 if _is_pistol_drawn() else 0
	if is_instance_valid(_weapon_after_stow):
		start = order.find(_weapon_after_stow.kind) + 1
	for offset in order.size():
		var weapon: PistolWeapon = _owned_weapons.get(order[(start + offset) % order.size()])
		if is_instance_valid(weapon):
			_select_weapon(weapon)
			return
	if _is_local_player:
		show_interaction_message("Rifle slot empty" if slot == 1 else "Pistol slot empty")


func capture_travel_weapon() -> PistolWeapon.TravelState:
	if _is_dead or not is_instance_valid(_pistol) or not _pistol.is_active():
		return null
	return _pistol.capture_travel_state()


func restore_travel_weapon(state: PistolWeapon.TravelState, level: Node) -> void:
	if state == null or not multiplayer.is_server() or _owned_weapons.has(state.kind) or pistol_mount == null:
		return
	for node: Node in level.find_children("*", "", true, false):
		var pickup := node as PistolPickup
		if pickup != null and pickup.weapon.kind == state.kind and pickup.interact(self, false):
			break
	if not _owned_weapons.has(state.kind):
		if state.kind == PistolWeapon.Kind.VECTOR:
			var pickup := VECTOR_PICKUP.instantiate() as PistolPickup
			level.add_child(pickup)
			pickup.interact(self, false)
		else:
			var weapon_scene: PackedScene = WEAPON_SCENES[state.kind]
			equip_pistol(weapon_scene.instantiate() as PistolWeapon)
	_pistol.restore_travel_state(state)


func capture_travel_inventory() -> Dictionary:
	var weapons: Array[PistolWeapon.TravelState] = []
	if not _is_dead:
		# Restore the last entry as the drawn weapon.
		for weapon: PistolWeapon in _owned_weapons.values():
			if weapon != _pistol:
				weapons.append(weapon.capture_travel_state())
		var drawn := capture_travel_weapon()
		if drawn != null:
			weapons.append(drawn)
	return {"weapons": weapons, "joints": joint_stock, "cigars": cigar_stock, "preferred": preferred_smoke_kind}


func restore_travel_inventory(inventory: Dictionary, level: Node) -> void:
	for weapon: PistolWeapon.TravelState in inventory.get("weapons", []):
		restore_travel_weapon(weapon, level)
	joint_stock = inventory.get("joints", 0)
	cigar_stock = inventory.get("cigars", 0)
	preferred_smoke_kind = inventory.get("preferred", 3)


func unequip_pistol(weapon: PistolWeapon) -> void:
	if _owned_weapons.get(weapon.kind) != weapon:
		return
	_owned_weapons.erase(weapon.kind)
	weapon_inventory_mask &= ~(1 << weapon.kind)
	weapon.hit_confirmed.disconnect(_on_pistol_hit)
	weapon.shot_fired.disconnect(weapon_shot.emit)
	if _pistol == weapon:
		_holster_weapon()
		if _owned_weapons.is_empty():
			_update_pistol_presentation(0.0)
		else:
			var next: PistolWeapon = _owned_weapons.values()[0]
			_draw_weapon(next, next.capture_travel_state())


func _on_pistol_hit(body_part: String) -> void:
	show_interaction_message("Hit %s" % body_part)


func apply_weapon_damage(damage: float, body_part: String) -> void:
	if not multiplayer.is_server() or _is_dead:
		return
	_health = _injuries.damage_health(_health, damage, body_part, true)
	if _is_local_player:
		_damage_feedback.pulse()
	health_changed.emit(_health, maximum_health)
	if _health <= 0.0:
		_die()


func _die() -> void:
	_handle_fire_release()
	_clear_smoking()
	if is_instance_valid(_dragged_corpse):
		_dragged_corpse.stop_drag()
	if _is_dead:
		return
	_is_dead = true
	_injuries.stop_bleeding()
	if loot_carrier != null:
		if loot_carrier.held_loot is PhysicalFurniture:
			loot_carrier.drop()
		loot_carrier.release_worn_duffel()
	var world := _network_world()
	if world != null:
		world.return_pocket_cash(self)
	_taunt_timer = 0.0
	_taunt_weight = 0.0
	_is_taunting = false
	velocity = Vector3.ZERO
	_collision_shape().set_deferred("disabled", true)
	for hitbox: Node in get_node("DamageHitboxes").get_children():
		(hitbox as CollisionObject3D).set_deferred("collision_layer", 0)
	var body_visual := get_node_or_null("CoolGuy") as Node3D
	if body_visual != null:
		_death_tween = create_tween()
		_death_tween.set_parallel()
		_death_tween.tween_property(body_visual, "rotation_degrees:x", -78.0, 0.45)
	player_died.emit()


func _collision_shape() -> CollisionShape3D:
	return get_node("CollisionShape3D") as CollisionShape3D


func _is_valid_interaction_target(target: Node3D) -> bool:
	if not is_instance_valid(target) or global_position.distance_to(target.global_position) > 3.5:
		return false
	interaction_ray.force_raycast_update()
	return interaction_ray.get_collider() == target


func server_throw() -> void:
	if multiplayer.is_server() and loot_carrier != null:
		loot_carrier.drop(true)


func _request_throw() -> void:
	var network_world: NetworkWorld = _network_world()
	if network_world != null and _is_network_active():
		network_world.request_throw()
	else:
		server_throw()


func server_taunt(hand_mode: int = -1, smoke_state: int = 0) -> void:
	if not multiplayer.is_server():
		return
	if hand_mode in [3, 4] and _smoking_session != null:
		if inventory_smoking and hand_mode != _smoke_kind:
			inventory_smoking = false
		_smoking_session.request(hand_mode, smoke_state)
		return
	inventory_smoking = false
	if _smoking_session != null:
		_smoking_session.clear()
	if _is_network_active():
		_rpc_play_taunt.rpc(hand_mode, smoke_state)
	else:
		_start_taunt(hand_mode, smoke_state)


func server_cancel_taunt() -> void:
	if _is_network_active():
		_rpc_cancel_taunt.rpc()
	else:
		_cancel_taunt()


@rpc("authority", "call_local", "reliable")
func _rpc_play_taunt(hand_mode: int = -1, smoke_state: int = 0, puffs: int = -1, puff_serial: int = -1, exhale_serial: int = -1) -> void:
	_start_taunt(hand_mode, smoke_state, puffs, puff_serial, exhale_serial)


func _publish_smoking_state(kind: int, state: int, puffs: int, puff_serial: int, exhale_serial: int) -> void:
	if state == SmokingVisual.OFF:
		inventory_smoking = false
	if _is_network_active():
		_rpc_play_taunt.rpc(kind, state, puffs, puff_serial, exhale_serial)
	else:
		_start_taunt(kind, state, puffs, puff_serial, exhale_serial)


@rpc("authority", "call_local", "reliable")
func _rpc_cancel_taunt() -> void:
	_cancel_taunt()


func _start_taunt(hand_mode: int = -1, smoke_state: int = 0, puffs: int = -1, puff_serial: int = -1, exhale_serial: int = -1) -> void:
	if _is_dead or (_held_furniture() != null and puffs < 0):
		return
	if hand_mode == 3 or hand_mode == 4:
		_smoke_kind = hand_mode
		_smoke_state = clampi(smoke_state, SmokingVisual.OFF, SmokingVisual.PINNED)
		if _smoke_state == SmokingVisual.HAND and PistolWeapon.uses_long_gun_pose(equipped_weapon_kind) and _is_pistol_drawn():
			_smoke_state = SmokingVisual.MOUTH
		if _smoking_visual != null:
			_smoking_visual.show_state(_smoke_kind, _smoke_state, puffs, puff_serial, exhale_serial)
		_taunt_timer = 0.0
		_is_taunting = false
		return
	_smoke_kind = 0
	_smoke_state = SmokingVisual.OFF
	if _smoking_visual != null:
		_smoking_visual.reset()
	if hand_mode >= 0:
		taunt_hand = hand_mode as TauntHand
	elif _is_local_player:
		var game_settings := get_node_or_null("/root/GameSettings")
		if game_settings != null:
			taunt_hand = game_settings.get_taunt_hand_enum() as TauntHand
	_taunt_timer = TAUNT_DURATION
	_is_taunting = true


func _cancel_taunt() -> void:
	_taunt_timer = 0.0
	_is_taunting = false


func _clear_smoking() -> void:
	inventory_smoking = false
	if _smoking_session != null:
		_smoking_session.clear()
	if _joint_effect != null:
		_joint_effect.clear()
	_smoke_state = SmokingVisual.OFF
	_last_smoke_tap_ms = -1000
	if _smoking_visual != null:
		_smoking_visual.reset()


func inventory_smoke_kind() -> int:
	if inventory_smoking and _smoke_kind in [3, 4]:
		return _smoke_kind
	if preferred_smoke_kind == 4:
		return 4 if cigar_stock > 0 or joint_stock == 0 else 3
	return 3 if joint_stock > 0 or cigar_stock == 0 else 4


func buy_smoke(kind: int, price: int) -> bool:
	if not multiplayer.is_server() or _is_dead or price <= 0 or kind not in [3, 4]:
		return false
	if pocket_cash < price:
		show_interaction_message("Need $%d in pocket cash" % price)
		return false
	pocket_cash -= price
	if kind == 3:
		joint_stock += 1
	else:
		cigar_stock += 1
	preferred_smoke_kind = kind
	show_interaction_message("%s added to Q · −$%d" % ["Joint" if kind == 3 else "Cigar", price])
	return true


func _use_inventory_smoke() -> void:
	if _smoking_session == null or _hands_occupied or _safe_carrying or _held_furniture() != null:
		return
	var kind := inventory_smoke_kind()
	if not inventory_smoking:
		if (joint_stock if kind == 3 else cigar_stock) <= 0:
			if _is_local_player:
				show_interaction_message("Smoking slot empty")
			return
		if kind == 3:
			joint_stock -= 1
		else:
			cigar_stock -= 1
		# Finish any cosmetic F gesture before starting a purchased item.
		if _smoke_state != SmokingVisual.OFF:
			_smoking_session.request(_smoke_kind, SmokingVisual.OFF)
		_last_smoke_tap_ms = -1000
		inventory_smoking = true
	_smoking_session.request(kind, _next_smoke_pose(kind))


func _next_smoke_pose(kind: int) -> int:
	var now := Time.get_ticks_msec()
	var next_pose := SmokingVisual.MOUTH
	if _smoke_kind == kind:
		if _smoke_state == SmokingVisual.MOUTH and now - _last_smoke_tap_ms <= 320:
			next_pose = SmokingVisual.PINNED
		elif _smoke_state in [SmokingVisual.MOUTH, SmokingVisual.PINNED]:
			next_pose = SmokingVisual.HAND
	_last_smoke_tap_ms = now
	return next_pose


func _request_taunt() -> void:
	var hand_mode: int = taunt_hand
	var game_settings := get_node_or_null("/root/GameSettings")
	if game_settings != null:
		var selection: int = game_settings.taunt_hands
		hand_mode = selection if selection >= 3 else game_settings.get_taunt_hand_enum()
		if selection < 3:
			taunt_hand = hand_mode as TauntHand
	var smoke_state: int = SmokingVisual.OFF
	if hand_mode >= 3:
		smoke_state = _next_smoke_pose(hand_mode)
	var network_world: NetworkWorld = _network_world()
	if network_world != null and _is_network_active():
		_start_taunt(hand_mode, smoke_state) # Predict pose; only the host consumes.
		network_world.request_taunt(hand_mode, smoke_state)
	else:
		server_taunt(hand_mode, smoke_state)


func _request_cancel_taunt() -> void:
	_cancel_taunt()
	var network_world: NetworkWorld = _network_world()
	if network_world != null and _is_network_active():
		network_world.request_cancel_taunt()


func _request_reset() -> void:
	var network_world: NetworkWorld = _network_world()
	if network_world != null and _is_network_active():
		network_world.request_reset()
	else:
		server_reset_to_spawn()


func _is_network_active() -> bool:
	return multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _network_world() -> NetworkWorld:
	return get_parent() as NetworkWorld


func reset_to_spawn() -> void:
	server_reset_to_spawn()


func restart_for_round(spawn: Transform3D) -> void:
	_injuries.clear()
	_damage_feedback.clear()
	_handle_fire_release()
	_clear_smoking()
	if is_instance_valid(_dragged_corpse):
		_dragged_corpse.stop_drag()
	# Called locally by the host-only round restart RPC, including guest visuals.
	if _death_tween != null:
		_death_tween.kill()
	_is_dead = false
	pocket_cash = 0
	joint_stock = 0
	cigar_stock = 0
	preferred_smoke_kind = 3
	_cash_reach_time = 0.0
	_health = maximum_health
	health_changed.emit(_health, maximum_health)
	if _body_model != null:
		_body_model.transform = _initial_body_transform
	_collision_shape().disabled = false
	if _damage_hitboxes != null:
		for hitbox: Node in _damage_hitboxes.get_children():
			(hitbox as CollisionObject3D).collision_layer = 2
	if is_instance_valid(_pistol):
		_pistol.hide()
		_pistol.deactivate()
		_pistol.clear_round_effects()
		# On guests this is a presentation copy, not a stand-owned weapon.
		if not multiplayer.is_server():
			_pistol.queue_free()
		_pistol = null
	for weapon: PistolWeapon in _owned_weapons.values():
		weapon.clear_round_effects()
		weapon.queue_free()
	_owned_weapons.clear()
	weapon_inventory_mask = 0
	_weapon_after_stow = null
	shotgun_action = Vector3.ZERO
	shotgun_modules = 0
	aa12_action = Vector4.ZERO
	scar_l_action = Vector3(0.0, -1.0, 0.0)
	ak103_action = Vector3(0.0, -1.0, 0.0)
	aa12_modules = 0
	beretta_modules = 0
	m1911_modules = 0
	vector_modules = 0
	mp5_modules = 0
	_spawn_transform = spawn
	if multiplayer.is_server():
		server_reset_to_spawn()
	global_transform = spawn
	velocity = Vector3.ZERO
	_server_movement = Vector2.ZERO
	_server_sprinting = false
	_server_jumping = false
	_server_jump_was_pressed = false
	_server_crouching = false
	_server_interacting = false
	_packing_station = null
	_hands_occupied = false
	furniture_path = NodePath()
	_furniture_ik_weight = 0.0
	_safe_carrying = false
	_safe_carrier = null
	_safe_handle = null
	_carry_weight = 0.0
	_throw_time = 0.0
	_reach_time = 0.0
	_taunt_timer = 0.0
	_taunt_weight = 0.0
	_is_taunting = false
	_interaction_message = ""
	_interaction_message_time = 0.0
	is_crouching = false
	_crouch_weight = 0.0
	_crouch_blend = 0.0
	(_collision_shape().shape as CapsuleShape3D).height = STANDING_HEIGHT
	_collision_shape().position = _standing_collision_position
	camera.position = _standing_camera_position
	camera.rotation = _spawn_camera_rotation
	if _damage_hitboxes != null:
		_damage_hitboxes.position = _standing_hitbox_position
	_look_yaw = rotation.y
	_look_pitch = camera.rotation.x
	locomotion_animation = &"Idle_loop"
	_locomotion_velocity = Vector2.ZERO
	_time_since_sprint = INF
	pistol_drawn = false
	weapon_pullback = 0.0
	pistol_aim_offset = Vector2.ZERO
	if pistol_mount != null:
		pistol_mount.restore_weapon_shadows()
		pistol_mount.reset_aim()
	_update_pistol_presentation(0.0)
	_restart_input_blocked = true


func server_reset_to_spawn() -> void:
	_clear_smoking()
	if not multiplayer.is_server():
		return
	if is_instance_valid(_packing_station):
		_packing_station.cancel_for(self)
	_packing_station = null
	_server_interacting = false
	if loot_carrier != null:
		loot_carrier.drop()
		loot_carrier.release_worn_duffel()
	if _safe_carrier != null:
		_safe_carrier.release_carrier(self)
	_hands_occupied = false
	_carry_weight = 0.0
	_throw_time = 0.0
	_reach_time = 0.0
	_taunt_timer = 0.0
	_taunt_weight = 0.0
	_is_taunting = false
	_safe_handle = null
	global_transform = _spawn_transform
	_server_crouching = false
	_set_crouching(false)
	_crouch_weight = 0.0
	_crouch_blend = 0.0
	_collision_shape().position = _standing_collision_position
	camera.position = _standing_camera_position
	if _damage_hitboxes != null:
		_damage_hitboxes.position = _standing_hitbox_position
	camera.rotation = _spawn_camera_rotation
	locomotion_animation = &"Idle_loop"
	_locomotion_velocity = Vector2.ZERO
	_time_since_sprint = INF
	if _pistol is HK416Weapon:
		(_pistol as HK416Weapon).time_since_sprint = _time_since_sprint
	pistol_aim_offset = Vector2.ZERO
	weapon_pullback = 0.0
	if _pistol != null:
		pistol_mount.reset_aim()
	velocity = Vector3.ZERO


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		if loot_carrier != null:
			loot_carrier.cancel_duffel_throw()
