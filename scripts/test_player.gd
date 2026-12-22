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
@export var starting_pocket_cash: int = 0
@export_range(1.0, 100.0, 0.5) var furniture_grip_strength: float = 36.0

const PlayerSettings := preload("res://scripts/game_settings.gd")
const STANDING_HEIGHT: float = 1.8
const CROUCH_HEIGHT: float = 1.2
const STANDING_CAMERA_Y: float = 1.42
const CROUCH_CAMERA_Y: float = 0.92
const CROUCH_TRANSITION_SPEED: float = 5.0
const CROUCH_HIP_DROP: float = 0.48
const CROUCH_BODY_CLIP_PITCH := deg_to_rad(40.0)

@onready var camera: Camera3D = $Camera3D
@onready var interaction_ray: RayCast3D = $Camera3D/InteractionRay
@onready var interaction_prompt: Label = $InteractionUI/InteractionPrompt
@onready var loot_carrier: LootCarrier = get_node_or_null("Camera3D/LootCarrier") as LootCarrier
@onready var pistol_mount: PistolAim = get_node_or_null("Camera3D/PistolMount") as PistolAim
@onready var _damage_hitboxes: HumanoidHitboxController = get_node_or_null("DamageHitboxes") as HumanoidHitboxController
@onready var _duffel_mount: Marker3D = get_node_or_null("DuffelBackMount")
@onready var _duffel_standing_y: float = _duffel_mount.position.y if _duffel_mount != null else 0.0

const THROW_DURATION: float = 0.35
const GRENADE_WINDUP := 0.46
const GRENADE_FOLLOW_THROUGH := 0.45
const GRENADE_READY := Vector3(0.20, -0.20, -0.45)
const GRENADE_PIN_REACH := Vector3(0.082, -0.14, -0.39)
const GRENADE_RELEASE := Vector3(0.15, -0.105, -0.40)
const REACH_DURATION: float = 0.32
const SAFE_GRIP_OUTWARD_OFFSET: float = 0.32
const SAFE_GRIP_TOWARD_PLAYER_OFFSET: float = 0.18
const TAUNT_DURATION: float = 1.8
const TAUNT_BLEND_SPEED_IN: float = 8.5
const TAUNT_BLEND_SPEED_OUT: float = 5.5
const MAX_LOOK_PITCH := deg_to_rad(85.0)
var _corpse_push_query := PhysicsShapeQueryParameters3D.new()
var _vehicle_session: StreetCarSession
var _impact_ragdoll: HumanoidRagdoll
var _vehicle_fall_time := 0.0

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
const BODY_DESERT_EAGLE := preload("res://assets/weapons/desert_eagle/desert_eagle_action.tscn")
const DESERT_EAGLE_GRIP := preload("res://assets/weapons/desert_eagle/grip.gd")
const BODY_REVOLVER := preload("res://scenes/objects/revolver_body.tscn")
const VIEW_REVOLVER := preload("res://scenes/objects/revolver_weapon.tscn")
const WEAPON_VIEWS: Dictionary[PistolWeapon.Kind, PackedScene] = {
	PistolWeapon.Kind.PISTOL: VIEW_PISTOL, PistolWeapon.Kind.AR15: VIEW_AR15, PistolWeapon.Kind.M1911: VIEW_M1911,
	PistolWeapon.Kind.HK416: preload("res://scenes/objects/hk416_weapon.tscn"),
	PistolWeapon.Kind.SCAR_L: preload("res://scenes/objects/scar_l_weapon.tscn"),
	PistolWeapon.Kind.AK103: preload("res://scenes/objects/ak103_weapon.tscn"),
	PistolWeapon.Kind.DESERT_EAGLE: preload("res://scenes/objects/desert_eagle_weapon.tscn"),
	PistolWeapon.Kind.VECTOR: preload("res://scenes/objects/vector_weapon.tscn"),
	PistolWeapon.Kind.MP5: preload("res://scenes/objects/mp5_weapon.tscn"),
	PistolWeapon.Kind.REMINGTON_870: preload("res://scenes/objects/remington_870_weapon.tscn"),
	PistolWeapon.Kind.REVOLVER: VIEW_REVOLVER,
	PistolWeapon.Kind.GLOCK: preload("res://scenes/objects/glock_weapon.tscn"),
	PistolWeapon.Kind.AA12: preload("res://scenes/objects/aa12_weapon.tscn"),
}
var _body_m1911: ModularSidearmAction
var _body_original_pistol: ModularSidearmAction
var _body_glock: Node3D
var _body_desert_eagle: SidearmAction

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
var _body_model: Node3D
var _body_avatar := PlayerSettings.Avatar.COOL_GUY
var _avatar: PlayerAvatarVisual
var _robber: HeistRobberVisual
var _balaclava: PlayerBalaclava
var _animated_avatar: AnimatedPlayerVisual
var _character_animation_player: AnimationPlayer
var avatar_kind: int = PlayerSettings.Avatar.COOL_GUY:
	set(value):
		value = PlayerAvatarCatalog.normalize(value)
		if value == avatar_kind:
			return
		avatar_kind = value
		if is_node_ready():
			_apply_avatar.call_deferred()
var robber_mask_on: bool = false:
	set(value):
		if robber_mask_on == value:
			return
		robber_mask_on = value
		if _balaclava != null:
			_balaclava.set_mask(value, true)
			if _is_local_player:
				show_interaction_message("Balaclava on" if value else "Balaclava off")
var robber_fire_serial: int = 0:
	set(value):
		if value != robber_fire_serial and value > 0:
			_robber_fire_time = HeistRobberVisual.FIRE_FRAME
			_body_shot_age = 0.0
		robber_fire_serial = value
var robber_aiming: bool = false
var _robber_fire_time := -1.0
var _body_shot_age := 1.0
var weapon_reload_time := -1.0
var weapon_reload_empty := false
var _visual_reload_time := -1.0
var _reload_after_smoking: Tween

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
var suppress_cash_pocket_reach: bool = false
var _auirel_wallet: int = -1
var _interaction_menu_open: bool = false
var _interaction_menu_start_pitch: float = 0.0
var _interaction_menu_target_pitch: float = 0.0
var pocket_cash: int = 0:
	set(value):
		var gained: int = value - pocket_cash
		pocket_cash = maxi(0, value)
		if gained > 0 and is_node_ready() and not suppress_cash_pocket_reach:
			_cash_reach_time = 0.35
			if _is_local_player:
				show_interaction_message("+$%d pocketed — not secured" % gained)
var hand_loot_path: NodePath
var _loot_grip_weight := 0.0
var _loot_reach_weight := 0.0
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
var _corpse_grip_weight := 0.0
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
enum WeaponSwitch { READY, LOWERING, RAISING }
enum QuickSlot { HANDS, RIFLE, SIDEARM, GRENADES, SMOKE_ACTION }
const WEAPON_LOWER_TIME := 0.20
const WEAPON_DRAW_TIME := 0.28
const SPRINT_CARRY_IN_TIME := 0.18
const SPRINT_CARRY_OUT_TIME := 0.12
const SCROLL_NEXT := -1
const SCROLL_PREVIOUS := -2
var selected_weapon_slot: int = QuickSlot.HANDS
var preferred_primary_kind: PistolWeapon.Kind = PistolWeapon.Kind.AR15
var preferred_sidearm_kind: PistolWeapon.Kind = PistolWeapon.Kind.PISTOL
var revolver_ammo: int = 0
var revolver_pose := Vector4i.ZERO
var weapon_switch_phase: WeaponSwitch = WeaponSwitch.READY:
	set(value):
		if weapon_switch_phase == value:
			return
		weapon_switch_phase = value
		if value == WeaponSwitch.RAISING:
			_weapon_raise = 0.0
var _weapon_raise: float = 1.0
var _weapon_sprint_weight: float = 0.0
var joint_stock: int = 0
var cigar_stock: int = 0
var preferred_smoke_kind: int = 3
var inventory_smoking: bool = false
var grenade_stock := Vector3i.ZERO
var grenade_kind: int = GrenadeModel.Kind.FRAG
enum GrenadeThrow { IDLE, PULLING_PIN, PRIMED, WINDUP, FOLLOW_THROUGH }
var grenade_throw_phase: GrenadeThrow = GrenadeThrow.IDLE:
	set(value):
		if value != grenade_throw_phase:
			_grenade_phase_time = 0.0
			_grenade_pose_time = 0.0
			if value == GrenadeThrow.IDLE:
				_grenade_release_requested = false
			if value in [GrenadeThrow.IDLE, GrenadeThrow.PULLING_PIN]:
				_grenade_pin_sound_played = false
		grenade_throw_phase = value
var _grenade_phase_time := 0.0
var _grenade_pose_time := 0.0
var _grenade_release_requested: bool = false
var _grenade_pin_sound_played: bool = false
var _grenade_serial: int = 0
var _grenade_hand: BoneAttachment3D
var _held_grenade: GrenadeModel
var _held_grenade_kind: int = -1
var _grenade_screen: CanvasLayer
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
var glock_modules := 0
var m1911_modules := 0
signal flashlight_toggled(enabled: bool)
var flashlight_on: bool = true
var allow_shoulder_flashlight: bool = false
var _shoulder_flashlight: SpotLight3D
var _flashlight_spill: OmniLight3D
const ZOMBIE_HIT_STREAMS: Array[AudioStream] = [
	preload("res://assets/audio/zombie/player_hit_1.wav"),
	preload("res://assets/audio/zombie/player_hit_2.wav"),
	preload("res://assets/audio/zombie/player_hit_3.wav"),
]
var _flashlight_audio: AudioStreamPlayer
var _melee_hit_audio: AudioStreamPlayer
var _body_ar15_aim: PistolBodyAim
var _body_revolver: BoneAttachment3D
var _body_revolver_aim: PistolBodyAim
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
var _first_person_torso: FirstPersonTorso
var _first_person_sleeves: FirstPersonSleeves
var _body_hands: MeshInstance3D


func _enter_tree() -> void:
	_body_model = get_node_or_null("CoolGuy") as Node3D
	_bind_avatar_components()
	var settings := get_node_or_null("/root/GameSettings") as PlayerSettings
	if settings != null and owner_peer_id == 1 and multiplayer.is_server():
		avatar_kind = settings.player_avatar
	if avatar_kind != PlayerSettings.Avatar.COOL_GUY:
		_replace_body()
	else:
		_bind_body_animator()


func _bind_avatar_components() -> void:
	_avatar = _body_model as PlayerAvatarVisual
	_robber = _body_model as HeistRobberVisual
	_animated_avatar = _body_model as AnimatedPlayerVisual


func _bind_body_animator() -> void:
	if _body_model == null:
		return
	_character_animation_player = _body_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	# Footsteps installs its contact tracks in the child _ready() callback.
	var authored := _avatar != null and _avatar.uses_authored_locomotion()
	if not authored and _character_animation_player != null and _resolve_animation_name(&"Run_loop").is_empty():
		_character_animation_player.add_animation_library(&"sprint", SPRINT_LOCOMOTION)


func _replace_body() -> void:
	if is_instance_valid(_impact_ragdoll):
		_impact_ragdoll.queue_free()
		_impact_ragdoll = null
	if is_instance_valid(_body_model):
		remove_child(_body_model)
		_body_model.queue_free()
	_first_person_torso = null
	_first_person_sleeves = null
	_body_hands = null
	_balaclava = null
	_body_model = _instantiate_avatar()
	_body_avatar = avatar_kind as PlayerSettings.Avatar
	_body_model.rotation.y = PI
	add_child(_body_model)
	_bind_avatar_components()
	_bind_body_animator()


func _instantiate_avatar() -> Node3D:
	return PlayerAvatarCatalog.instantiate_avatar(avatar_kind)


func _apply_avatar() -> void:
	if not is_inside_tree() or _body_avatar == avatar_kind:
		return
	if is_instance_valid(_pistol_hands):
		camera.remove_child(_pistol_hands)
		_pistol_hands.queue_free()
		_pistol_hands = null
	_grenade_hand = null
	_held_grenade = null
	_held_grenade_kind = -1
	_robber_fire_time = -1.0
	_replace_body()
	_initial_body_transform = _body_model.transform
	if _is_dead and _animated_avatar == null:
		_body_model.rotation_degrees.x = -78.0
	if is_instance_valid(_vehicle_session):
		_body_model.hide()
	var footsteps := get_node_or_null("Footsteps") as FootstepController
	if footsteps != null:
		footsteps.bind_animation_player(_character_animation_player)
	_setup_body()
	if _is_dead and _animated_avatar != null:
		_play_character_animation(&"Dead")


func _ready() -> void:
	add_to_group(&"players")
	add_to_group(GameGrenade.FLASH_TARGETS)
	pocket_cash = starting_pocket_cash
	_cash_reach_time = 0.0
	process_priority = 100
	_injuries = BulletInjuries.new()
	_injuries.name = "BulletInjuries"
	add_child(_injuries)
	_injuries.setup(get_node("DamageHitboxes"))
	_damage_feedback = preload("res://scripts/presentation/damage_feedback.gd").new()
	add_child(_damage_feedback)
	_grenade_screen = preload("res://scripts/presentation/grenade_screen.gd").new()
	add_child(_grenade_screen)
	_injuries.fatal_bleeding.connect(func() -> void: apply_weapon_damage(_health, "bleed_out"))
	_health = maximum_health
	if _body_model != null:
		_initial_body_transform = _body_model.transform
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
	_setup_body()

	if loot_carrier != null:
		loot_carrier.carry_state_changed.connect(_on_carry_state_changed)
		loot_carrier.loot_thrown.connect(_on_loot_thrown)

	if pistol_mount != null:
		pistol_mount.visible = false
	if _is_local_player:
		var game_settings := get_node_or_null("/root/GameSettings")
		if game_settings != null and "mouse_sensitivity" in game_settings:
			mouse_sensitivity = float(game_settings.get("mouse_sensitivity"))
			if not game_settings.settings_changed.is_connected(_on_game_settings_changed):
				game_settings.settings_changed.connect(_on_game_settings_changed)
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED



func _setup_body() -> void:
	if _body_model == null:
		return
	_enable_player_shadows()
	if _character_animation_player != null:
		_character_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		if _animated_avatar != null:
			_character_animation_player.animation_finished.connect(_on_authored_animation_finished)
	_play_character_animation(&"Idle_loop")

	_skeleton = _body_model.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton == null:
		return
	if _avatar != null:
		_avatar.calibrate_rig()
	_balaclava = prepare_avatar_mask(_body_model, _skeleton)
	_update_body_view_layers()
	if _damage_hitboxes != null and _damage_hitboxes.get_skeleton() != _skeleton:
		_damage_hitboxes.bind_skeleton(_skeleton)
	if _smoking_visual == null:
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
	else:
		_smoking_visual.bind_skeleton(_skeleton)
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
		if _avatar == null or not _avatar.uses_custom_clips():
			_character_animation_player.add_animation_library(&"pistol", PISTOL_LOCOMOTION)
			_character_animation_player.add_animation_library(&"ar15", RIFLE_LOCOMOTION)
			_character_animation_player.add_animation_library(&"desert_eagle", DESERT_EAGLE_GRIP.LOCOMOTION)
			_character_animation_player.add_animation_library(&"vector", VECTOR_LOCOMOTION)
			_character_animation_player.add_animation_library(&"mp5", MP5_LOCOMOTION)
			_character_animation_player.add_animation_library(&"remington_870", REMINGTON_870_LOCOMOTION)
		_body_pistol = BODY_PISTOL.instantiate() as BoneAttachment3D
		_skeleton.add_child(_body_pistol)
		_body_pistol.find_child("AnimationPlayer", true, false).name = "PistolAnimationPlayer"
		_body_original_pistol = _body_pistol.get_child(0) as ModularSidearmAction
		_body_m1911 = preload("res://assets/weapons/m1911/m1911_action.tscn").instantiate() as ModularSidearmAction
		_body_m1911.hide()
		_body_pistol.add_child(_body_m1911)
		_body_m1911.anim.name = "M1911AnimationPlayer"
		_body_desert_eagle = BODY_DESERT_EAGLE.instantiate() as SidearmAction
		_body_desert_eagle.hide()
		_body_pistol.add_child(_body_desert_eagle)
		_body_desert_eagle.anim.name = "DesertEagleAnimationPlayer"
		for sidearm: SidearmAction in [_body_original_pistol, _body_m1911, _body_desert_eagle]:
			sidearm.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_body_glock = preload("res://assets/weapons/cartoon_pistol/glock_body.tscn").instantiate() as Node3D
		_body_glock.transform = Transform3D(
			Basis(
				Vector3(0.9023963, -0.2899571, 0.3187562),
				Vector3(-0.3467142, -0.0493298, 0.9366727),
				Vector3(-0.2558708, -0.9557674, -0.1450474)
			),
			Vector3(-0.0252791, 0.0434564, -0.0083781)
		)
		_body_glock.hide()
		_body_pistol.add_child(_body_glock)
		var body_glock_action := _body_glock.get_node(^"CartoonPistol") as CartoonPistol
		body_glock_action.anim.name = "GlockAnimationPlayer"
		body_glock_action.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_body_ar15 = BODY_AR15.instantiate() as BoneAttachment3D
		_body_ar15_model = _body_ar15.get_node("CartoonAR15") as HK416Model
		_body_hk416_model = _body_ar15.get_node("HK416") as HK416Model
		var hk416_grip := _body_hk416_model.get_node("RightHandGrip") as Marker3D
		_body_hk416_model.transform = hk416_grip.transform.affine_inverse()
		_body_scar_l_model = _body_ar15.get_node(^"SCARL") as SCARLModel
		var scar_l_grip := _body_scar_l_model.get_node(^"RightHandGrip") as Marker3D
		_body_scar_l_model.transform = scar_l_grip.transform.orthonormalized().inverse()
		_body_ak103_model = _body_ar15.get_node(^"AK103") as AK103Model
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
		_body_ak103_model.transform = _body_ak103_model.body_mount_transform
		_body_revolver = BODY_REVOLVER.instantiate() as BoneAttachment3D
		_skeleton.add_child(_body_revolver)
		var revolver_model := _body_revolver.get_child(0) as CartoonRevolver
		revolver_model.anim.name = "RevolverAnimationPlayer"
		_body_pistol_aim = _setup_body_weapon_aim(_body_pistol, &"BodyPistolAim")
		_body_pistol_aim.setup_glock(_body_glock.get_node(^"CartoonPistol") as CartoonPistol, _body_glock)
		_body_ar15_aim = _setup_body_weapon_aim(_body_ar15, &"BodyAR15Aim")
		_body_revolver_aim = _setup_body_weapon_aim(_body_revolver, &"BodyRevolverAim")
		_body_revolver_aim.setup_revolver(revolver_model)
		_body_ar15_aim.rifle = true
		_body_ar15_aim.setup_rifle_support(_body_ar15_model)
		_update_body_pistol_shadows()
	if _smoking_visual != null:
		_smoking_visual.apply_after_weapon_grip()
	# The mask gesture takes over the left arm after the weapon grip.
	_skeleton.move_child(_left_hand_ik, -1)


func _on_game_settings_changed() -> void:
	if _is_local_player:
		var game_settings := get_node_or_null("/root/GameSettings")
		if game_settings != null:
			taunt_hand = game_settings.get_taunt_hand_enum() as TauntHand
			if "mouse_sensitivity" in game_settings:
				mouse_sensitivity = float(game_settings.get("mouse_sensitivity"))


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
			if not game_settings.player_avatar_changed.is_connected(_request_avatar):
				game_settings.player_avatar_changed.connect(_request_avatar)
			if multiplayer.is_server() and owner_peer_id == 1:
				avatar_kind = game_settings.player_avatar
	interaction_ray.enabled = _is_local_player or (multiplayer_api != null and multiplayer_api.is_server())
	_update_body_view_layers()
	_update_body_pistol_shadows()
	interaction_prompt.visible = false
	if _is_local_player and interaction_crosshair != null:
		interaction_crosshair.visible = not _is_pistol_drawn()


func _request_avatar(avatar: int) -> void:
	if not _is_local_player or _vehicle_tumbling():
		return
	var world := _network_world()
	if world != null and _is_network_active():
		world.request_player_avatar(avatar)
	elif multiplayer.is_server():
		avatar_kind = avatar
		robber_mask_on = false


func server_toggle_robber_mask() -> void:
	if multiplayer.is_server() and not _is_dead and not _restart_input_blocked and not is_instance_valid(_vehicle_session):
		robber_mask_on = not robber_mask_on


func _request_robber_mask() -> void:
	var world := _network_world()
	if world != null and _is_network_active():
		world.request_robber_mask()
	else:
		server_toggle_robber_mask()


func _on_carry_state_changed(is_carrying: bool) -> void:
	_hands_occupied = is_carrying
	var furniture := loot_carrier.held_loot as PhysicalFurniture
	furniture_path = get_path_to(furniture) if furniture != null else NodePath()
	var loot := loot_carrier.held_loot
	hand_loot_path = get_path_to(loot) if loot != null and furniture == null and loot.ensure_hand_grips() else NodePath()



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
	if is_instance_valid(_vehicle_session) or _vehicle_tumbling():
		return
	_advance_weapon_switch(delta)
	_interaction_message_time = maxf(0.0, _interaction_message_time - delta)
	if _interaction_message_time <= 0.0:
		_interaction_message = ""
	if grenade_throw_phase != GrenadeThrow.IDLE:
		_grenade_pose_time = _grenade_phase_time if multiplayer.is_server() else _grenade_pose_time + delta
	if _balaclava != null:
		_balaclava.advance(delta)
	_update_locomotion_animation(delta)
	var furniture := _held_furniture()
	_update_furniture_body(furniture, delta)
	# Evaluate a fresh animation pose before procedural offsets and IK. Otherwise
	# a foot target can sample last frame's solved pose and feed it back into IK.
	if _skeleton != null:
		_skeleton.clear_bones_global_pose_override()
		_skeleton.reset_bone_poses()
	if _character_animation_player != null:
		_sample_body_animation(delta)
	_update_crouch_presentation(delta)
	# Camera height must be final before the viewmodel caches world-space
	# hand IK targets. Updating it afterwards left wrists one frame behind.
	_update_pistol_presentation(delta)
	if _interaction_menu_open:
		_look_pitch = lerpf(_look_pitch, _interaction_menu_target_pitch, 1.0 - exp(-8.0 * delta))
		_apply_camera_pose(_look_pitch)
	_update_first_person_body_view()
	if grenade_throw_phase != GrenadeThrow.IDLE and _robber == null and _animated_avatar == null:
		_update_grenade_torso()
	_update_grenade_hand()
	if _is_local_player and _pistol_hands != null and _held_grenade != null and (_is_grenade_ready() or _is_grenade_recovering()):
		_pistol_hands.follow_grenade(_grenade_model_pose(), _held_grenade, _grenade_pin_weight(), _grenade_grip_weight(), not _is_grenade_recovering())
	_update_hand_ik(furniture, delta)
	_update_arm_animation(delta)
	if _smoking_visual != null:
		_smoking_visual.hands_busy = not _can_use_grenade_hand() or selected_weapon_slot == QuickSlot.GRENADES \
			or _weapon_uses_support_hand() or _mask_hand_weight() > 0.0 \
			or (_is_pistol_drawn() and PistolWeapon.uses_long_gun_pose(equipped_weapon_kind))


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
	elif is_instance_valid(_dragged_corpse):
		target.origin += Vector3(0.0, 0.0, -0.14)
	elif _is_dead or _body_model.transform.is_equal_approx(target):
		return
	_body_model.transform = _body_model.transform.interpolate_with(target, minf(delta * 12.0, 1.0))


func _update_pistol_presentation(delta: float) -> void:
	if pistol_mount == null:
		return
	var drawn := _is_pistol_drawn()
	if multiplayer.is_server():
		pistol_drawn = drawn
		weapon_reload_time = _pistol.get_magazine_reload_time() if drawn else -1.0
		weapon_reload_empty = drawn and _pistol.uses_empty_reload()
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
		elif _pistol is GlockWeapon:
			glock_modules = _pistol.get_module_mask()
		if not drawn:
			pistol_aim_offset = Vector2.ZERO
			weapon_pullback = 0.0
	var rifle := PistolWeapon.is_rifle(equipped_weapon_kind)
	var long_gun := PistolWeapon.uses_long_gun_pose(equipped_weapon_kind)
	var sidearm_revolver := equipped_weapon_kind == PistolWeapon.Kind.REVOLVER
	var fired := _body_shot_age == 0.0
	_body_shot_age = minf(1.0, _body_shot_age + delta)
	if multiplayer.is_server() or weapon_reload_time < 0.0 or _visual_reload_time < 0.0 \
			or absf(_visual_reload_time - weapon_reload_time) > 0.10:
		_visual_reload_time = weapon_reload_time
	else:
		_visual_reload_time = minf(_visual_reload_time + delta, weapon_reload_time + 0.035)
	if drawn and long_gun and _smoke_state == SmokingVisual.HAND:
		if multiplayer.is_server():
			server_taunt(_smoke_kind, SmokingVisual.MOUTH)
		else:
			_start_taunt(_smoke_kind, SmokingVisual.MOUTH)
	if _body_pistol != null:
		_body_pistol.visible = drawn and not long_gun and not sidearm_revolver
		_body_m1911.visible = equipped_weapon_kind == PistolWeapon.Kind.M1911
		_body_m1911.set_modules(m1911_modules)
		_body_original_pistol.visible = equipped_weapon_kind == PistolWeapon.Kind.PISTOL
		_body_original_pistol.set_modules(beretta_modules)
		_body_glock.visible = equipped_weapon_kind == PistolWeapon.Kind.GLOCK
		_set_body_glock_modules(glock_modules)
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
		if is_instance_valid(_body_shotgun_model) and _body_shotgun_model.visible:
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
		_body_revolver.visible = drawn and sidearm_revolver
		_body_ar15_aim.rifle = equipped_weapon_kind == PistolWeapon.Kind.AR15
		_body_ar15_aim.sample_weapon(_visual_reload_time if _body_ar15_model.visible else -1.0,
			_body_shot_age if _body_ar15_model.visible else 1.0,
			HK416Weapon.EXTENDED_MAGAZINE_CAPACITY if rifle_modules & HK416Model.Module.EXTENDED_MAGAZINE else AR15Weapon.MAGAZINE_SIZE)
		if _body_revolver.visible:
			if multiplayer.is_server() and _pistol is RevolverWeapon:
				revolver_pose = _pistol.revolver.presentation_snapshot()
			var model := _body_revolver.get_child(0) as CartoonRevolver
			model.apply_presentation_snapshot(revolver_pose)
	var show_hands := drawn and _is_local_player
	var show_grenade_hands := _is_local_player and (_is_grenade_ready() or (_is_grenade_recovering() and _held_grenade != null))
	var sprint_view_weight := smoothstep(-0.74, -0.22, _look_pitch)
	var show_sprint_hands := _is_local_player and not drawn and not _is_dead and not show_grenade_hands \
		and locomotion_animation == &"Run_loop" and sprint_view_weight > 0.0 \
		and not _has_visible_body_arm_action() and _mask_hand_weight() == 0.0 \
		and (_smoking_visual == null or not _smoking_visual.is_using_hand())
	if show_hands and not multiplayer.is_server() and (_pistol == null or _pistol.kind != equipped_weapon_kind):
		# The server holds the actual weapon. This copy supplies the guest's view.
		if _pistol != null:
			_pistol.hide()
			pistol_mount.restore_weapon_shadows()
			_pistol.queue_free()
		var view_scene: PackedScene = WEAPON_VIEWS[equipped_weapon_kind]
		_pistol = view_scene.instantiate() as PistolWeapon
		pistol_mount.mount_weapon(_pistol, _weapon_raise)
		_pistol.visible = true
	if show_hands and not multiplayer.is_server():
		if _pistol is M1911Weapon:
			_pistol.set_modules(m1911_modules)
		elif _pistol is GlockWeapon:
			_pistol.set_modules(glock_modules)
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
		elif _pistol is RevolverWeapon:
			_pistol.revolver.apply_presentation_snapshot(revolver_pose)
		else:
			_pistol.set_modules(rifle_modules if rifle else beretta_modules)
		if not _pistol is RevolverWeapon:
			_pistol.sample_sidearm_reload(_visual_reload_time, weapon_reload_empty)
	if _module_menu != null and _module_menu.visible:
		if not show_hands or _module_menu.weapon != _pistol or _is_dead or _restart_input_blocked:
			_module_menu.close()
		else:
			_module_menu.sync_options(_pistol.get_module_mask())
	var was_showing_hands := pistol_mount.visible
	if not show_hands and was_showing_hands:
		if _pistol != null:
			_pistol.cancel_trigger()
		pistol_mount.reset_aim()
	if not multiplayer.is_server() and not drawn and selected_weapon_slot == 0 and is_instance_valid(_pistol):
		_pistol.hide()
		pistol_mount.restore_weapon_shadows()
		_pistol.queue_free()
		_pistol = null
	pistol_mount.visible = show_hands
	_update_shoulder_flashlight(show_hands)
	if _is_local_player and interaction_crosshair != null:
		interaction_crosshair.visible = not drawn and weapon_switch_phase == WeaponSwitch.READY
	var ready_to_aim := weapon_switch_phase == WeaponSwitch.READY
	var aiming := show_hands and ready_to_aim and _is_aiming_pistol()
	var handling_weapon := _visual_reload_time >= 0.0 or _body_shot_age < 0.18 \
		or (is_instance_valid(_pistol) and _pistol.is_firing_or_reloading())
	var body_aiming := aiming if _is_local_player else robber_aiming
	var sprint_carry := drawn and locomotion_animation == &"Run_loop" and not is_crouching and not body_aiming and not handling_weapon
	if drawn:
		var duration := SPRINT_CARRY_IN_TIME if sprint_carry else SPRINT_CARRY_OUT_TIME
		_weapon_sprint_weight = move_toward(_weapon_sprint_weight, 1.0 if sprint_carry else 0.0, delta / duration)
	else:
		_weapon_sprint_weight = 0.0
	var sprint_blend := smoothstep(0.0, 1.0, _weapon_sprint_weight)
	if show_hands or show_grenade_hands or show_sprint_hands:
		if _pistol_hands == null:
			_setup_pistol_hands()
	if show_hands:
		var following_camera := ready_to_aim and not aiming and sprint_blend == 0.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if following_camera:
			var pitch_range := Vector2(-MAX_LOOK_PITCH, MAX_LOOK_PITCH) - Vector2.ONE * _look_pitch
			var camera_delta := pistol_mount.follow_free_aim(delta, pitch_range)
			if not camera_delta.is_zero_approx():
				_apply_look_delta(camera_delta)
		pistol_mount.update_pose(delta, aiming, following_camera, _pistol.get_reload_hand_weight(), _weapon_raise, sprint_blend)
	if show_hands or was_showing_hands:
		_apply_camera_pose(_look_pitch)
	if show_hands:
		_pistol.update_view_sight(camera, pistol_mount.inspecting_weapon or pistol_mount.get_pullback() > 0.15)
	if _pistol_hands != null:
		var show_view_hands := show_hands or show_grenade_hands or show_sprint_hands
		if _pistol_hands.visible != show_view_hands:
			_pistol_hands.set_drawn(show_view_hands)
		if show_hands:
			_pistol_hands.follow(_pistol, pistol_mount.get_pullback(), pistol_mount.get_inspection_weight(), sprint_blend)
			var mask_weight := _mask_hand_weight()
			if mask_weight > 0.0:
				var hand_height := _balaclava.grab_in_head().y - 0.17
				var fingers := Vector3(0.46, 1.0, 0.0).normalized()
				var wrist := Basis(Vector3.BACK, fingers, Vector3.BACK.cross(fingers))
				_pistol_hands.follow_support_hand(camera.global_transform * Transform3D(wrist,
					Vector3(-0.16, hand_height, -0.20)), mask_weight)
		elif show_sprint_hands:
			_pistol_hands.follow_unarmed_sprint(sprint_view_weight)
	if _smoking_visual != null:
		_smoking_visual.sidearm_hands = _pistol_hands if show_hands and not long_gun else null
	if _body_pistol_aim != null:
		_body_pistol_aim.active = _body_pistol.visible
		if _body_pistol.visible:
			if equipped_weapon_kind == PistolWeapon.Kind.GLOCK:
				_body_pistol_aim.sidearm = null
				_body_pistol_aim.sample_weapon(_visual_reload_time, _body_shot_age)
			else:
				var sidearm := _body_original_pistol as SidearmAction
				match equipped_weapon_kind:
					PistolWeapon.Kind.M1911: sidearm = _body_m1911
					PistolWeapon.Kind.DESERT_EAGLE: sidearm = _body_desert_eagle
				sidearm.sample_presentation(_visual_reload_time, weapon_reload_empty, _body_shot_age, fired)
				_body_pistol_aim.sidearm = sidearm
				_body_pistol_aim.reload_time = _visual_reload_time
				_body_pistol_aim.sidearm_empty_reload = weapon_reload_empty
		else:
			_body_pistol_aim.sidearm = null
		_body_ar15_aim.active = drawn and long_gun
		_body_ar15_aim.reload_time = _visual_reload_time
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
		_body_revolver_aim.active = drawn and sidearm_revolver
		if drawn:
			var offset := pistol_mount.get_aim_offset() if show_hands else pistol_aim_offset
			var body_aim := _body_ar15_aim if long_gun else _body_pistol_aim
			if sidearm_revolver:
				body_aim = _body_revolver_aim
			var lowered := (-global_basis.z + Vector3.DOWN + global_basis.x * 0.23).normalized()
			body_aim.aim_direction = lowered.slerp(pistol_mount.get_aim_direction(offset), smoothstep(0.0, 1.0, _weapon_raise))
			body_aim.draw_weight = _weapon_raise
			body_aim.weapon_kind = equipped_weapon_kind
			body_aim.shot_age = _body_shot_age
			body_aim.pullback = pistol_mount.get_pullback() if show_hands else weapon_pullback
			body_aim.sprint_weight = sprint_blend
			body_aim.ads_weight = move_toward(body_aim.ads_weight, 1.0 if body_aiming else 0.0, delta * 8.0)


func _setup_body_weapon_aim(attachment: BoneAttachment3D, node_name: StringName) -> PistolBodyAim:
	var aim := PistolBodyAim.new()
	aim.name = node_name
	aim.active = false
	aim.authored_avatar = _animated_avatar
	_skeleton.add_child(aim)
	aim.setup(attachment)
	aim.neutral_aim_direction = (_skeleton.global_basis.inverse() * -camera.global_basis.z).normalized()
	return aim


func _update_body_pistol_shadows() -> void:
	if _body_pistol == null:
		return
	var body_layer := PlayerViewLayers.EXTERNAL_BODY if _is_local_player else 1
	for attachment: BoneAttachment3D in [_body_pistol, _body_ar15, _body_revolver]:
		for part: GeometryInstance3D in attachment.find_children("*", "GeometryInstance3D", true, false):
			part.layers = body_layer


func _setup_pistol_hands() -> void:
	if _skeleton == null:
		return
	var body_hands := _avatar.hands_mesh if _avatar != null else _body_model.find_child("CH_Hands", true, false) as MeshInstance3D
	var body_top := _find_body_garment()
	if body_hands == null or body_top == null:
		return
	_pistol_hands = PistolHands.new()
	_pistol_hands.name = "PistolHands"
	camera.add_child(_pistol_hands)
	var tracksuit := _avatar != null and _avatar.has_procedural_tracksuit_sleeves()
	var retarget := _avatar != null and _avatar.uses_grip_retargeting()
	var accessory := _avatar.wrist_accessory if _avatar != null else null
	_pistol_hands.setup(_skeleton, body_hands, body_top, tracksuit, retarget, accessory)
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
	_right_hand_ik.use_magnet = true
	_right_hand_ik.influence = 0.0
	_skeleton.add_child(_right_hand_ik)
	_right_hand_ik.target_node = NodePath("../RightHandTarget")

	_left_hand_ik = SkeletonIK3D.new()
	_left_hand_ik.name = "LeftHandIK"
	_left_hand_ik.root_bone = &"LeftUpperArm"
	_left_hand_ik.tip_bone = &"LeftHand"
	_left_hand_ik.use_magnet = true
	# The carry and mask targets are populated on demand. A fresh rig
	# must let the weapon modifiers pose both wrists from its first frame.
	_left_hand_ik.influence = 0.0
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
	var corpse := _dragged_corpse as HumanoidRagdoll
	var dragging := is_instance_valid(corpse)
	_corpse_grip_weight = move_toward(_corpse_grip_weight, 1.0 if dragging else 0.0, delta * 6.0)
	if dragging:
		_right_hand_target.global_transform = corpse.get_underarm_grip(true)
		_left_hand_target.global_transform = corpse.get_underarm_grip(false)
		_right_hand_ik.set_influence(_corpse_grip_weight)
		_left_hand_ik.set_influence(_corpse_grip_weight)
		return
	if _held_grenade != null and (_is_grenade_ready() or _is_grenade_recovering()):
		var swing := smoothstep(0.65, 0.95, _grenade_pose_time / GRENADE_WINDUP) \
			if grenade_throw_phase == GrenadeThrow.WINDUP else (1.0 if _is_grenade_recovering() else 0.0)
		var pitch := lerpf(clampf(camera.rotation.x, -0.48, 0.48) * 0.62, camera.rotation.x, swing)
		var frame := Transform3D(global_basis * Basis(Vector3.RIGHT, pitch), camera.global_position)
		var model_pose := frame * _grenade_body_pose()
		_right_hand_target.global_transform = model_pose * _held_grenade.wrist_pose(false)
		var elbows := global_position + Vector3.UP * (camera.position.y - 0.49)
		_right_hand_ik.set_magnet_position(_skeleton.to_local(elbows + global_basis.x * 0.43))
		_left_hand_ik.set_magnet_position(_skeleton.to_local(elbows - global_basis.x * 0.41))
		var hand_weight := 1.0
		if _is_grenade_recovering() and grenade_count() == 0:
			hand_weight -= smoothstep(0.16, GRENADE_FOLLOW_THROUGH, _grenade_pose_time)
		_right_hand_ik.set_influence(hand_weight)
		var pin_weight := _grenade_pin_weight()
		if pin_weight > 0.0:
			_left_hand_target.global_transform = model_pose * _held_grenade.wrist_pose(true)
		_left_hand_ik.set_influence(pin_weight)
		return
	var loot := get_node_or_null(hand_loot_path) as CarryableLoot if not hand_loot_path.is_empty() else null
	if loot != null and loot.ensure_hand_grips():
		var contact := _loot_contact_weight(loot)
		# Do not keep the previous frame's grip if the item rotates out of
		# reach. Re-engaging contact is eased once both sides line up.
		_loot_grip_weight = minf(contact, move_toward(_loot_grip_weight, contact, delta * 7.0))
		_loot_reach_weight = move_toward(_loot_reach_weight, 1.0, delta * 8.0)
		_right_hand_target.global_transform = _loot_hand_target(loot.right_hand_grip, true)
		_left_hand_target.global_transform = _loot_hand_target(loot.left_hand_grip, false)
		var elbow_center := global_position + Vector3.UP * (camera.position.y - 0.53)
		_right_hand_ik.set_magnet_position(_skeleton.to_local(elbow_center + global_basis.x * 0.38))
		_left_hand_ik.set_magnet_position(_skeleton.to_local(elbow_center - global_basis.x * 0.38))
		_right_hand_ik.set_influence(_loot_reach_weight)
		_left_hand_ik.set_influence(_loot_reach_weight)
		return
	_loot_grip_weight = 0.0
	_loot_reach_weight = 0.0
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
		var mask_weight := _mask_hand_weight()
		if mask_weight > 0.0:
			var head := _skeleton.get_bone_global_pose(_skeleton.find_bone(&"Head"))
			var face := _skeleton.global_transform * head
			var fingers := (face.basis.y - face.basis.x * 0.56).normalized()
			var palm := -face.basis.z.normalized()
			var grab := face * _balaclava.grab_in_head()
			_left_hand_target.global_transform = Transform3D(Basis(palm, fingers, palm.cross(fingers)),
				grab - fingers * 0.075 + face.basis.z * 0.032)
			_left_hand_ik.set_magnet_position(_skeleton.to_local(grab - global_basis.x * 0.28 + Vector3.DOWN * 0.30))
			_left_hand_ik.set_influence(mask_weight)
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


func _weapon_uses_support_hand() -> bool:
	if not _is_pistol_drawn():
		return false
	if _visual_reload_time >= 0.0:
		return true
	if is_instance_valid(_body_shotgun_model) and _body_shotgun_model.visible and _body_shotgun_model.load_weight > 0.0:
		return true
	if is_instance_valid(_body_aa12_model) and _body_aa12_model.visible and _body_aa12_model.load_weight > 0.0:
		return true
	return is_instance_valid(_body_revolver) and _body_revolver.visible and (_body_revolver.get_child(0) as CartoonRevolver).is_reloading()


func _mask_hand_weight() -> float:
	if _balaclava == null or not _can_use_grenade_hand() or selected_weapon_slot == QuickSlot.GRENADES \
			or _smoke_state == SmokingVisual.HAND or _weapon_uses_support_hand():
		return 0.0
	if _smoking_visual != null and _smoking_visual.is_using_hand():
		return 0.0
	return _balaclava.hand_weight()


func _grenade_model_pose() -> Transform3D:
	var ready_basis := Basis.from_euler(Vector3(0.22, -1.05, -0.13)).rotated(Vector3.RIGHT, 0.24)
	var ready_pose := Transform3D(ready_basis, GRENADE_READY)
	if grenade_throw_phase == GrenadeThrow.IDLE:
		return ready_pose
	var primed_basis := Basis.from_euler(Vector3(0.32, -0.82, -0.07)).rotated(Vector3.RIGHT, 0.24)
	var primed := Transform3D(primed_basis, GRENADE_PIN_REACH)
	if grenade_throw_phase == GrenadeThrow.PULLING_PIN:
		return ready_pose.interpolate_with(primed, smoothstep(0.0, 0.17, _grenade_pose_time))
	if grenade_throw_phase == GrenadeThrow.PRIMED:
		return primed
	var release := _grenade_release_pose()
	if grenade_throw_phase == GrenadeThrow.WINDUP:
		# Raise the grip with the forearm as the hand draws back beside the shoulder.
		var draw_basis := Basis.from_euler(Vector3(1.06, -1.50, 0.10)).rotated(Vector3.RIGHT, 1.62)
		var draw := Transform3D(draw_basis, Vector3(0.37, 0.095, -0.11))
		var windup_progress := _grenade_pose_time / GRENADE_WINDUP
		if windup_progress < 0.65:
			return primed.interpolate_with(draw, smoothstep(0.0, 0.65, windup_progress))
		var forward_swing := clampf(inverse_lerp(0.65, 1.0, windup_progress), 0.0, 1.0)
		return draw.interpolate_with(release, forward_swing * forward_swing)
	var finish := Transform3D(_grenade_knuckles_up(Basis.from_euler(Vector3(-1.25, -0.54, -0.30))),
		Vector3(-0.035, -0.26, -0.40))
	var follow_through_progress := _grenade_pose_time / GRENADE_FOLLOW_THROUGH
	if follow_through_progress < 0.38:
		return release.interpolate_with(finish, 1.0 - pow(1.0 - follow_through_progress / 0.38, 2.0))
	return finish.interpolate_with(ready_pose, smoothstep(0.38, 1.0, follow_through_progress))


func _grenade_release_pose() -> Transform3D:
	return Transform3D(_grenade_knuckles_up(Basis.from_euler(Vector3(0.50, -1.03, -0.24))), GRENADE_RELEASE)


func _grenade_knuckles_up(orientation: Basis) -> Basis:
	if not is_instance_valid(_held_grenade):
		return orientation
	# Rotate the grip and prop together around the wrist's finger axis.
	var wrist := orientation * _held_grenade.wrist_pose(false).basis
	var up := Vector3.UP.slide(wrist.y)
	if up.is_zero_approx():
		return orientation
	return orientation.rotated(wrist.y, wrist.x.signed_angle_to(up.normalized(), wrist.y))


func _grenade_body_pose() -> Transform3D:
	var pose := _grenade_model_pose()
	# The body skeleton's shoulders sit behind and below the first-person rig.
	var extension := 0.0
	if grenade_throw_phase == GrenadeThrow.WINDUP:
		extension = smoothstep(GRENADE_WINDUP * 0.72, GRENADE_WINDUP, _grenade_pose_time)
	elif _is_grenade_recovering():
		extension = 1.0 - smoothstep(0.0, 0.18, _grenade_pose_time)
	pose.origin += Vector3(0.0, -0.15, 0.23).lerp(Vector3(0.0, -0.12, 0.12), extension)
	return pose


func _grenade_pin_weight() -> float:
	if grenade_throw_phase != GrenadeThrow.PULLING_PIN:
		return 0.0
	return smoothstep(0.0, 0.13, _grenade_pose_time) * (1.0 - smoothstep(
		GrenadeModel.PIN_STOW_TIME, GrenadeModel.PIN_PULL_TIME, _grenade_pose_time))


func _grenade_grip_weight() -> float:
	const RELEASE_GRIP := 0.20
	if grenade_throw_phase == GrenadeThrow.WINDUP:
		return lerpf(1.0, RELEASE_GRIP, smoothstep(GRENADE_WINDUP - 0.075, GRENADE_WINDUP, _grenade_pose_time))
	if _is_grenade_recovering():
		var releasing := RELEASE_GRIP * (1.0 - smoothstep(0.0, 0.055, _grenade_pose_time))
		var next_grip := smoothstep(0.22, GRENADE_FOLLOW_THROUGH, _grenade_pose_time) if grenade_count() > 0 else 0.0
		return maxf(releasing, next_grip)
	return 1.0 if _is_grenade_ready() else 0.0


func _update_grenade_torso() -> void:
	if _skeleton == null or not _can_use_grenade_hand():
		return
	var twist: float
	if grenade_throw_phase == GrenadeThrow.WINDUP:
		var phase := _grenade_pose_time / GRENADE_WINDUP
		twist = -0.33 * smoothstep(0.0, 0.65, phase) + 0.51 * smoothstep(0.65, 1.0, phase)
	elif grenade_throw_phase == GrenadeThrow.FOLLOW_THROUGH:
		var phase := _grenade_pose_time / GRENADE_FOLLOW_THROUGH
		twist = (0.18 + 0.13 * smoothstep(0.0, 0.22, phase)) * (1.0 - smoothstep(0.22, 1.0, phase))
	else:
		return
	var chest := _skeleton.find_bone(&"Chest")
	if chest < 0:
		return
	var chest_pose := _skeleton.get_bone_global_pose(chest)
	var up := (_skeleton.global_basis.inverse() * Vector3.UP).normalized()
	chest_pose.basis = Basis(up, twist) * chest_pose.basis
	_skeleton.set_bone_global_pose(chest, chest_pose)


func _loot_contact_weight(loot: CarryableLoot) -> float:
	var right := loot.right_hand_grip.global_position
	var left := loot.left_hand_grip.global_position
	var local_right := to_local(right)
	var local_left := to_local(left)
	# Require each wrist to be on its own side and the object upright.
	var sides := minf(local_right.x, -local_left.x)
	var upright := loot.global_basis.y.normalized().dot(Vector3.UP)
	var facing := loot.global_basis.z.normalized().dot(global_basis.z.normalized())
	var alignment := smoothstep(0.025, 0.12, sides) * smoothstep(0.77, 0.96, upright) * smoothstep(0.45, 0.87, facing)
	if is_zero_approx(alignment):
		return 0.0
	return alignment * minf(
		_loot_arm_reach(right, _bone_right_upper, _bone_right_lower, _bone_right_hand),
		_loot_arm_reach(left, _bone_left_upper, _bone_left_lower, _bone_left_hand)
	)


func _loot_arm_reach(target: Vector3, upper: int, lower: int, hand: int) -> float:
	if mini(upper, mini(lower, hand)) < 0:
		return 0.0
	var arm_length := _skeleton.get_bone_rest(lower).origin.length() + _skeleton.get_bone_rest(hand).origin.length()
	var reach := _skeleton.get_bone_global_pose(upper).origin.distance_to(_skeleton.to_local(target))
	return 1.0 - smoothstep(arm_length + 0.025, arm_length + 0.11, reach)


func _loot_hand_target(grip: Marker3D, right_hand: bool) -> Transform3D:
	# Open the hands outside the item while it rises and turns. This approach
	# pose stays on the correct side even when the prop's markers are reversed.
	var side := 1.0 if right_hand else -1.0
	var player_axes := global_basis.orthonormalized()
	var approach_position := global_position + player_axes * Vector3(side * 0.31, camera.position.y - 0.60, -0.22)
	var approach := _loot_wrist_pose(player_axes, approach_position, side)
	var contact := _loot_wrist_pose(grip.global_basis.orthonormalized(), grip.global_position, side)
	return approach.interpolate_with(contact, smoothstep(0.0, 1.0, _loot_grip_weight))


func _loot_wrist_pose(axes: Basis, point: Vector3, side: float) -> Transform3D:
	var fingers := (axes.y - axes.x * side * 0.15 - axes.z * 0.39).normalized()
	var wrist_x := axes.x.slide(fingers).normalized()
	return Transform3D(Basis(wrist_x, fingers, wrist_x.cross(fingers)), point)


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
	var following_through := _is_grenade_recovering()
	var holding_grenade := _is_grenade_ready() and not following_through
	var right_blend: float = 0.0 if _safe_carrying else maxf(arm_blend, 0.9 if holding_grenade else 0.0)
	var left_blend: float = 0.0 if _safe_carrying else arm_blend
	# Brief right-hand acknowledgement; the left arm never enters a cash carry pose.
	if _cash_reach_time > 0.0 and not _safe_carrying:
		right_blend = maxf(right_blend, sin((1.0 - _cash_reach_time / 0.35) * PI) * 0.55)

	var do_right_taunt: bool = _taunt_weight > 0.001 and (taunt_hand == TauntHand.RIGHT or taunt_hand == TauntHand.BOTH) and not (_safe_carrying and (safe_right_hand or solo_safe_pull)) and not (holding_grenade or following_through)
	var do_left_taunt: bool = _taunt_weight > 0.001 and (taunt_hand == TauntHand.LEFT or taunt_hand == TauntHand.BOTH) and not (_safe_carrying and (safe_left_hand or solo_safe_pull))

	# Blend right arm rotations
	var final_r_upper_rot: Vector3
	var final_r_lower_rot: Vector3
	var final_r_hand_rot: Vector3
	var eff_right_blend: float = right_blend * (1.0 - _loot_reach_weight)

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
	var eff_left_blend: float = left_blend * (1.0 - _loot_reach_weight)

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
	var grenade_grip := _grenade_grip_weight()
	var pin_weight := _grenade_pin_weight() if holding_grenade else 0.0
	for index: int in range(_finger_bones.size()):
		var bone_idx: int = _finger_bones[index]
		if bone_idx < 0:
			continue
		var is_right_finger: bool = index < 15
		var finger_idx_in_hand: int = index % 15
		if is_right_finger and (holding_grenade or following_through):
			var curl := GrenadeModel.finger_pose(finger_idx_in_hand, false, grenade_grip)
			_set_finger_bone_rotation(bone_idx, curl, 0.85)
			continue
		if not is_right_finger and pin_weight > 0.0:
			# The thumb and index hook the ring while the other fingers curl back.
			var curl := GrenadeModel.finger_pose(finger_idx_in_hand, true, 1.0)
			_set_finger_bone_rotation(bone_idx, curl, pin_weight)
			continue
		if _loot_reach_weight > 0.0:
			var joint := finger_idx_in_hand % 3
			var support_curl := Vector3(9.0, 14.0, 10.0)[joint]
			var curl := lerpf(3.0, support_curl, _loot_grip_weight)
			_set_finger_bone_rotation(bone_idx, Vector3(deg_to_rad(-curl), 0, 0), _loot_reach_weight)
			continue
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


func _find_body_garment() -> MeshInstance3D:
	if _avatar != null and _avatar.garment != null:
		return _avatar.garment
	return _body_model.find_child("CH_Sweater", true, false) as MeshInstance3D


func _update_body_view_layers() -> void:
	if _body_model != null:
		PlayerViewLayers.set_head_layer(_body_model, PlayerViewLayers.EXTERNAL_BODY if _is_local_player else 1)
		var upper_layers := PlayerViewLayers.EXTERNAL_BODY | PlayerViewLayers.UPPER_BODY if _is_local_player else 1
		PlayerViewLayers.set_upper_body_layer(_body_model, upper_layers)
		_body_hands = _avatar.hands_mesh if _avatar != null else _body_model.find_child("CH_Hands", true, false) as MeshInstance3D
		if _is_local_player and _skeleton != null and (_first_person_torso == null or _first_person_sleeves == null):
			var garment := _find_body_garment()
			if garment != null:
				if _first_person_torso == null:
					var overlay := _avatar.torso_overlay if _avatar != null else null
					_first_person_torso = FirstPersonTorso.from_garment(garment, _skeleton, overlay)
				if _first_person_sleeves == null:
					var tracksuit := _avatar != null and _avatar.has_procedural_tracksuit_sleeves()
					_first_person_sleeves = FirstPersonSleeves.from_garment(garment, _skeleton, tracksuit)
		elif not _is_local_player:
			if _first_person_torso != null:
				_first_person_torso.hide()
			if _first_person_sleeves != null:
				_first_person_sleeves.hide()


func _update_first_person_body_view() -> void:
	if not _is_local_player:
		if _first_person_torso != null:
			_first_person_torso.hide()
		if _first_person_sleeves != null:
			_first_person_sleeves.hide()
		return
	# Keep the lower body in view when the camera intersects the collar or high outerwear.
	var stand_limit := _avatar.standing_clip_pitch_rad if _avatar != null else MAX_LOOK_PITCH
	var limit := lerpf(stand_limit, CROUCH_BODY_CLIP_PITCH, _crouch_weight)
	var steep := _look_pitch < -limit
	var running := locomotion_animation == &"Run_loop" and not is_crouching
	var high_collar_crouched := _avatar != null and _avatar.hides_top_in_crouch() and (is_crouching or _crouch_weight > 0.0)
	var view_hands := is_instance_valid(_pistol_hands) and _pistol_hands.visible
	var hide_upper := steep or running or high_collar_crouched or (_animated_avatar != null and view_hands)
	var cull_mask := camera.cull_mask | PlayerViewLayers.UPPER_BODY
	if hide_upper:
		cull_mask &= ~PlayerViewLayers.UPPER_BODY
	if camera.cull_mask != cull_mask:
		camera.cull_mask = cull_mask
	if _first_person_torso != null:
		_first_person_torso.visible = hide_upper or view_hands
		if _first_person_torso.visible:
			_first_person_torso.fit_to_eye(camera.global_position, running)
	# Keep tucked sleeves and hands visible for body-rig actions or steep-lookdown sprint when view hands hide.
	var looking_down_sprint := running and _look_pitch <= -0.74
	var show_body_arms := hide_upper and not view_hands and (looking_down_sprint or _has_visible_body_arm_action() or _mask_hand_weight() > 0.0)
	if _first_person_sleeves != null:
		_first_person_sleeves.visible = show_body_arms
	if _body_hands != null and not view_hands:
		var hands_layers := PlayerViewLayers.EXTERNAL_BODY | PlayerViewLayers.UPPER_BODY
		if show_body_arms:
			hands_layers |= PlayerViewLayers.FIRST_PERSON
		if _body_hands.layers != hands_layers:
			_body_hands.layers = hands_layers
		var accessory := _avatar.wrist_accessory if _avatar != null else null
		if accessory != null:
			accessory.layers = hands_layers


func _has_visible_body_arm_action() -> bool:
	return is_instance_valid(_dragged_corpse) or _hands_occupied or _safe_carrying or is_instance_valid(_packing_station) or _cash_reach_time > 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not _is_local_player or _interaction_menu_open:
		return
	var world := _network_world()
	if world != null and world.is_waiting_for_session_choice() and not event.is_action_pressed("ui_cancel"):
		return
	var has_drawn_pistol := _can_fire_weapon()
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
	elif _is_dead or _restart_input_blocked or _vehicle_tumbling():
		return
	elif is_instance_valid(_vehicle_session):
		_vehicle_session.handle_input(event)
	elif event.is_action_pressed(&"toggle_balaclava") and not event.is_echo() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_request_robber_mask()
	elif not event.is_echo() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("quick_rifle"):
		_request_quick_slot(QuickSlot.RIFLE)
	elif not event.is_echo() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("quick_pistol"):
		_request_quick_slot(QuickSlot.SIDEARM)
	elif not event.is_echo() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("quick_unarmed"):
		_request_quick_slot(QuickSlot.HANDS)
	elif has_drawn_pistol and _pistol is VectorWeapon and not event.is_echo() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("drop_weapon"):
		_request_drop_weapon()
	elif not event.is_echo() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("quick_grenade"):
		_request_quick_slot(QuickSlot.GRENADES)
	elif not event.is_echo() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.is_action_pressed("quick_smoke"):
		_request_quick_slot(QuickSlot.SMOKE_ACTION)
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_request_quick_slot(SCROLL_NEXT if event.button_index == MOUSE_BUTTON_WHEEL_UP else SCROLL_PREVIOUS)
		elif _is_fire_click(event):
			var settings_menu := get_node_or_null("/root/SettingsMenu")
			if settings_menu != null and settings_menu.visible:
				return
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				_handle_captured_fire_press()
	elif event is InputEventMouseButton and not event.pressed and _is_fire_click(event):
		_handle_fire_release()
		if selected_weapon_slot == 3:
			_request_throw(true)
	elif event.is_action_pressed("reset_position"):
		if weapon_switch_phase != WeaponSwitch.READY or selected_weapon_slot == 3:
			return
		if has_drawn_pistol:
			_request_weapon_reload()
		else:
			_request_reset()
	elif event.is_action_pressed("interact") and not event.is_echo():
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_request_interaction()
	elif event.is_action_pressed("toggle_flashlight") and not event.is_echo():
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _is_dead and not _restart_input_blocked:
			toggle_flashlight()
	elif event.is_action_pressed("shoot"):
		if has_drawn_pistol:
			_fire_equipped_weapon()
	elif event.is_action_released("shoot"):
		_handle_fire_release()
	elif event.is_action_pressed("reload"):
		if has_drawn_pistol:
			_request_weapon_reload()
	elif has_drawn_pistol and event.is_action_pressed("toggle_fire_mode") and not event.is_echo() \
			and (_pistol is RevolverWeapon or (_pistol is GlockWeapon and event is InputEventKey and event.shift_pressed)):
		_change_weapon_action()
	elif event.is_action_pressed("taunt") and not event.is_echo():
		var game_settings := get_node_or_null("/root/GameSettings")
		if game_settings != null and game_settings.taunt_hands >= 3:
			_request_taunt()
		elif has_drawn_pistol:
			if _pistol.is_active():
				_change_weapon_action()
		else:
			_request_taunt()
	elif event.is_action_pressed("toggle_fire_mode") and not event.is_echo():
		if has_drawn_pistol and _pistol.is_active():
			_change_weapon_action()
	elif event.is_action_released("taunt") or event.is_action_released("toggle_fire_mode"):
		if taunt_mode == TauntTriggerMode.HOLD:
			_request_cancel_taunt()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var look_delta: Vector2 = -event.relative * mouse_sensitivity
		if has_drawn_pistol and (_weapon_sprint_weight <= 0.0 or _is_aiming_pistol()):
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
	return is_instance_valid(_pistol) and (_pistol.is_active() or weapon_switch_phase == WeaponSwitch.LOWERING) and not _is_dead and not _safe_carrying and not _hands_occupied and not is_instance_valid(_dragged_corpse) and not is_instance_valid(_packing_station) and _cash_reach_time <= 0.0


func _can_fire_weapon() -> bool:
	return weapon_switch_phase == WeaponSwitch.READY and _is_pistol_drawn() and is_instance_valid(_pistol) \
		and not is_instance_valid(_weapon_after_stow)


func _is_aiming_pistol() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed(&"aim") \
		and (not is_instance_valid(_pistol) or _pistol.can_enter_ads())


func _is_fire_click(event: InputEventMouseButton) -> bool:
	return event.button_index == MOUSE_BUTTON_LEFT


func _handle_captured_fire_press() -> void:
	if weapon_switch_phase != WeaponSwitch.READY:
		return
	if _can_fire_weapon():
		_fire_equipped_weapon()
	else:
		_request_throw()


func _fire_equipped_weapon() -> void:
	if _weapon_sprint_weight > 0.0:
		# Raise the visible muzzle before either weapon can emit its first shot.
		_weapon_sprint_weight = 0.0
		pistol_mount.raise_for_shot()
	if _is_network_active() and not multiplayer.is_server():
		var world := _network_world()
		if world != null:
			world.request_weapon_fire()
		return
	_pistol.pull_trigger()


func _handle_fire_release() -> void:
	if _is_network_active() and not multiplayer.is_server():
		var world := _network_world()
		if world != null:
			world.request_weapon_fire_release()
		return
	if _pistol != null:
		_pistol.release_trigger()


func server_fire_weapon() -> void:
	if not multiplayer.is_server() or _restart_input_blocked or _interaction_menu_open or not _can_fire_weapon():
		return
	if _weapon_sprint_weight > 0.0:
		_weapon_sprint_weight = 0.0
		if pistol_mount != null:
			pistol_mount.raise_for_shot()
	_pistol.pull_trigger()


func server_release_weapon_fire() -> void:
	if not multiplayer.is_server() or not is_instance_valid(_pistol):
		return
	_pistol.release_trigger()


func _change_weapon_action() -> void:
	var message := _pistol.toggle_fire_mode()
	if not message.is_empty():
		show_interaction_message(message)


func _physics_process(delta: float) -> void:
	if _vehicle_tumbling():
		_update_vehicle_tumble(delta)
		return
	if _is_dead or is_instance_valid(_vehicle_session) or _collision_shape().disabled:
		return
	if _is_local_player:
		_collect_and_submit_input()
		if loot_carrier != null:
			var can_charge := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _restart_input_blocked
			loot_carrier.update_duffel_throw(delta, Input.is_action_pressed(&"throw_duffel"), can_charge)
	if multiplayer.is_server():
		_simulate_server_movement(delta)
		_update_cash_packing(delta)
		_advance_grenade_throw(delta)
	elif _is_local_player:
		_update_interaction_prompt()
	if _is_local_player and is_instance_valid(_pistol) and _is_pistol_drawn():
		_pistol.motion.sample_movement(global_position, not multiplayer.is_server() or is_on_floor(), delta)
		pistol_mount.sample_obstruction()


func _collect_and_submit_input() -> void:
	var network_world := _network_world()
	if _restart_input_blocked and not Input.is_anything_pressed():
		_restart_input_blocked = false
	if _interaction_menu_open or _restart_input_blocked:
		if network_world != null and _is_network_active():
			network_world.submit_player_input(Vector2.ZERO, false, false, _look_yaw, _look_pitch)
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
	var aiming := _is_aiming_pistol()
	if network_world != null and _is_network_active():
		network_world.submit_player_input(
			movement, Input.is_action_pressed("sprint"), jumping,
			_look_yaw, _look_pitch, aim_offset, crouching, interacting, pullback, aiming
		)
	else:
		set_server_input(
			movement, Input.is_action_pressed("sprint"), jumping,
			_look_yaw, _look_pitch, aim_offset, crouching, interacting, pullback, aiming
		)


func set_server_input(
	movement: Vector2, sprinting: bool, jumping: bool, yaw: float, pitch: float,
	aim_offset: Vector2 = Vector2.ZERO, crouching: bool = false, interacting: bool = false, pullback: float = 0.0,
	aiming: bool = false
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
	robber_aiming = aiming and _is_pistol_drawn()


func _simulate_server_movement(delta: float) -> void:
	if _is_dead:
		return
	if not is_on_floor():
		velocity += get_gravity() * delta

	_update_authoritative_crouch()
	var furniture := _held_furniture()
	var corpse := _dragged_corpse as HumanoidRagdoll
	var dragging := is_instance_valid(corpse)
	var movement := _server_movement
	if dragging:
		# Backpedalling has the most leverage. Side steps and pushing forward
		# stay slower so the body can follow the grip.
		movement.x *= 0.60
		if movement.y < 0.0:
			movement.y *= 0.50
	var direction: Vector3 = global_basis * Vector3(movement.x, 0.0, movement.y)
	if not dragging and _server_jumping and not _server_jump_was_pressed and is_on_floor() and not is_crouching and furniture == null:
		velocity.y = jump_speed
	_server_jump_was_pressed = _server_jumping

	var is_sprinting: bool = (
		_server_sprinting and not dragging and not is_crouching and furniture == null and direction.length_squared() > 0.01
	)
	var speed := crouch_speed if is_crouching else (sprint_speed if is_sprinting else walk_speed)
	if _safe_carrying:
		speed = minf(speed, 1.5)
	if dragging:
		speed = minf(speed, 1.2)
	velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
	if furniture != null:
		velocity = furniture.limit_actor_motion(self, velocity, delta)
	if dragging:
		var planar_velocity := velocity.slide(Vector3.UP).limit_length(speed)
		velocity = corpse.limit_drag_velocity(self, planar_velocity) + Vector3.UP * velocity.y
	_push_nearby_corpses(direction, delta)
	var was_grounded := is_on_floor()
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
	if dragging and is_moving and travel.dot(global_basis.z) > 0.10:
		locomotion_animation = &"DragBack"
	if _animated_avatar != null:
		var relative_motion := global_basis.inverse() * Vector3(_locomotion_velocity.x, 0.0, _locomotion_velocity.y)
		locomotion_animation = _animated_avatar.movement_clip(locomotion_animation, Vector2(relative_motion.x, relative_motion.z),
			is_on_floor(), was_grounded, velocity.y > 0.0, delta)

	if _is_local_player:
		_update_interaction_prompt()

	if global_position.y < -5.0:
		server_reset_to_spawn()


func _push_nearby_corpses(direction: Vector3, delta: float) -> void:
	# Query only at foot height. Corpse contacts use explicit impulses so
	# walk speed and capsule recovery cannot inject energy into limb joints.
	var query := _corpse_push_query
	if query.shape == null:
		var reach := SphereShape3D.new()
		reach.radius = 0.52
		query.shape = reach
		query.collision_mask = HumanoidRagdoll.CORPSE_LAYER
	query.transform.origin = global_position + Vector3.UP * 0.25
	var touched: Array[HumanoidRagdoll] = []
	var forward := direction.normalized()
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 32):
		var bone := hit.collider as CorpseBone
		if bone == null:
			continue
		var ragdoll := bone.ragdoll as HumanoidRagdoll
		if ragdoll == null or ragdoll in touched:
			continue
		ragdoll.push_from_player(self, forward, delta)
		touched.append(ragdoll)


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
			_pistol.cancel_trigger()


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
	var stance_weight := 1.0 if is_crouching else 0.0
	if is_instance_valid(_dragged_corpse):
		stance_weight = maxf(stance_weight, 0.57)
	_crouch_blend = move_toward(_crouch_blend, stance_weight, CROUCH_TRANSITION_SPEED * delta)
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
	if _animated_avatar != null and (_is_dead or _character_animation_player.current_animation in [&"CrouchIdle", &"CrouchWalk"]):
		return
	if _robber != null and not is_instance_valid(_dragged_corpse):
		var clip := _character_animation_player.current_animation
		if not clip in [&"Aim", &"Fire", &"ThrowGrenade"]:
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
		prompt = "Move slowly to drag  ·  E — Release"
	if _interaction_message_time > 0.0:
		prompt = _interaction_message
	if loot_carrier != null:
		if prompt.is_empty():
			prompt = loot_carrier.get_prompt(target, _held_furniture())
	if prompt.is_empty() and target != null and target.has_method("get_prompt"):
		prompt = target.get_prompt(self) if target is StreetCarDoor else target.call("get_prompt") as String
	if prompt.is_empty() and target != null and not target is StreetCarDoor and target.has_method("interact"):
		prompt = "Press E to interact"
	interaction_prompt.text = prompt
	interaction_prompt.visible = not prompt.is_empty() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _update_locomotion_animation(delta: float = 0.0) -> void:
	if _is_dead:
		return
	if _animated_avatar != null:
		_update_authored_animation(delta)
		return
	if _robber != null:
		_update_robber_animation()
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
	if animation_name == &"DragBack":
		animation_name = &"Walk_loop"
		playback_speed = -1.2 / maxf(walk_speed, 0.01)
	elif is_instance_valid(_dragged_corpse) and animation_name == &"Walk_loop":
		playback_speed = 0.8 / maxf(walk_speed, 0.01)
	_play_character_animation(animation_name, playback_speed)


func _update_robber_animation() -> void:
	var moving := locomotion_animation != &"Idle_loop"
	var armed := _is_pistol_drawn()
	var aiming := _is_aiming_pistol() if _is_local_player else robber_aiming
	var clip := locomotion_animation
	var speed := sprint_animation_speed if clip == &"Run_loop" else 1.0
	if grenade_throw_phase != GrenadeThrow.IDLE:
		clip = &"ThrowGrenade"
	elif armed and _robber_fire_time >= 0.0:
		clip = &"Fire"
	elif clip == &"DragBack":
		clip = &"Walk_loop"
		speed = -1.2 / walk_speed
	elif armed and aiming:
		clip = &"Aim"
	elif is_crouching:
		clip = &"CrouchWalk" if moving else &"CrouchIdle"
	elif armed:
		if clip == &"Run_loop":
			speed *= sprint_speed / maxf(walk_speed, 0.01)
		clip = &"ArmedWalk" if moving else &"ArmedIdle"
	_play_character_animation(clip, speed, 0.14 if clip not in [&"Fire", &"ThrowGrenade"] else 0.0)


func _update_authored_animation(delta: float) -> void:
	var gesture := _animated_avatar.gesture_clip(delta)
	var armed := _is_pistol_drawn()
	var aiming := _is_aiming_pistol() if _is_local_player else robber_aiming
	var moving := locomotion_animation != &"Idle_loop"
	var clip := locomotion_animation
	var speed := 1.0
	if grenade_throw_phase != GrenadeThrow.IDLE:
		clip = &"ThrowGrenade"
	elif locomotion_animation == &"JumpStart":
		speed = _animated_avatar.animator.get_animation(clip).length / AnimatedPlayerVisual.JUMP_PREP
	elif locomotion_animation == &"Land":
		speed = _animated_avatar.animator.get_animation(clip).length / AnimatedPlayerVisual.LAND_RECOVERY
	elif locomotion_animation == &"Fall":
		pass
	elif locomotion_animation == &"DragBack":
		clip = &"WalkBack"
		speed = 0.75
	elif armed and _authored_reload_time() >= 0.0 and not moving and not is_crouching:
		clip = &"Reload"
	elif armed and weapon_switch_phase == WeaponSwitch.RAISING and not moving and not is_crouching:
		clip = &"Draw"
	elif armed and weapon_switch_phase == WeaponSwitch.LOWERING and not moving and not is_crouching:
		clip = &"Holster"
	elif armed and _robber_fire_time >= 0.0:
		clip = &"Fire"
	elif is_crouching:
		clip = &"CrouchWalk" if moving else &"CrouchIdle"
	elif gesture == &"HitReact" and not moving:
		clip = gesture
	elif armed and aiming:
		clip = &"AimWalk" if moving else &"Aim"
	elif armed:
		clip = &"ArmedRun" if locomotion_animation == &"Run_loop" else (&"ArmedWalk" if moving else &"ArmedIdle")
	elif not moving and not gesture.is_empty() and not _has_visible_body_arm_action():
		clip = gesture
	elif locomotion_animation == &"Run_loop":
		clip = &"Sprint"
	_play_character_animation(clip, speed, 0.10 if clip not in [&"Fire", &"ThrowGrenade", &"Reload", &"Draw", &"Holster"] else 0.0)


func _authored_reload_time() -> float:
	match equipped_weapon_kind:
		PistolWeapon.Kind.REVOLVER:
			return revolver_pose.y * 0.001 if CartoonRevolver.CLIPS[revolver_pose.x] == &"Reload" else -1.0
		PistolWeapon.Kind.REMINGTON_870:
			return shotgun_action.y if int(shotgun_action.x) == Remington870Model.Action.LOAD else -1.0
		PistolWeapon.Kind.AA12:
			return aa12_action.y * 1.4 if int(aa12_action.x) == AA12Model.Action.RELOAD else -1.0
	return _visual_reload_time


func _sample_body_animation(delta: float) -> void:
	var clip := _character_animation_player.current_animation
	if _animated_avatar != null and clip in [&"Reload", &"Draw", &"Holster"]:
		var length := _character_animation_player.current_animation_length
		var time := _authored_reload_time() * (1.0 if equipped_weapon_kind == PistolWeapon.Kind.REVOLVER else 1.55)
		if clip != &"Reload":
			time = length * (_weapon_raise if clip == &"Draw" else 1.0 - _weapon_raise)
		_character_animation_player.seek(clampf(time, 0.0, length - 0.001), true)
	elif (_robber != null or _animated_avatar != null) and clip == &"Fire" and _robber_fire_time >= 0.0:
		_character_animation_player.seek(_robber_fire_time, true)
		_robber_fire_time += delta
		if _robber_fire_time >= _character_animation_player.current_animation_length:
			_robber_fire_time = -1.0
	elif (_robber != null or _animated_avatar != null) and clip == &"ThrowGrenade":
		var pin := _animated_avatar.grenade_pin_time if _animated_avatar != null else HeistRobberVisual.GRENADE_PIN_FRAME
		var release := _animated_avatar.grenade_release_time if _animated_avatar != null else HeistRobberVisual.GRENADE_RELEASE_FRAME
		var sample_time := pin
		match grenade_throw_phase:
			GrenadeThrow.PULLING_PIN:
				sample_time = pin * clampf(_grenade_pose_time / GrenadeModel.PIN_PULL_TIME, 0.0, 1.0)
			GrenadeThrow.WINDUP:
				sample_time = lerpf(pin, release, clampf(_grenade_pose_time / GRENADE_WINDUP, 0.0, 1.0))
			GrenadeThrow.FOLLOW_THROUGH:
				sample_time = lerpf(release, _character_animation_player.current_animation_length,
					clampf(_grenade_pose_time / GRENADE_FOLLOW_THROUGH, 0.0, 1.0))
		_character_animation_player.seek(sample_time, true)
	else:
		if _animated_avatar != null:
			_robber_fire_time = maxf(-1.0, _robber_fire_time - delta)
		_character_animation_player.advance(delta)


func _on_authored_animation_finished(clip: StringName) -> void:
	if clip == &"Death" and _is_dead:
		_play_character_animation(&"Dead", 1.0, 0.06)


func _play_character_animation(animation_name: StringName, playback_speed: float = 1.0, blend: float = -1.0) -> void:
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
		_character_animation_player.play(resolved_name, blend, 1.0, playback_speed < 0.0)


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
	else:
		aliases = [StringName(String(requested_name) + "_loop")]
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
	for node: Node in _body_model.find_children("*", "GeometryInstance3D", true, false):
		var geometry: GeometryInstance3D = node as GeometryInstance3D
		if geometry != null:
			geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func begin_vehicle_drive(session: StreetCarSession) -> bool:
	if not _is_local_player or not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return false
	if _is_dead or _restart_input_blocked or _interaction_menu_open or is_instance_valid(_vehicle_session):
		return false
	if _hands_occupied or _safe_carrying or is_instance_valid(_packing_station) or is_instance_valid(_dragged_corpse):
		return false
	if grenade_throw_phase != GrenadeThrow.IDLE or inventory_smoking:
		show_interaction_message("Free both hands before driving")
		return false
	_vehicle_session = session
	velocity = Vector3.ZERO
	_collision_shape().set_deferred(&"disabled", true)
	_damage_hitboxes.set_hitboxes_active(false)
	interaction_ray.enabled = false
	if is_instance_valid(_pistol):
		_pistol.cancel_trigger()
	if loot_carrier != null:
		loot_carrier.cancel_duffel_throw()
		if loot_carrier.worn_duffel != null:
			loot_carrier.worn_duffel.hide()
	_body_model.hide()
	interaction_prompt.hide()
	pistol_mount.hide()
	if _pistol_hands != null:
		_pistol_hands.hide()
	if interaction_crosshair != null:
		interaction_crosshair.hide()
	return true


func make_vehicle_avatar() -> Node3D:
	return _instantiate_avatar()


func prepare_avatar_mask(model: Node3D, skeleton: Skeleton3D) -> PlayerBalaclava:
	if model is PlayerAvatarVisual:
		return (model as PlayerAvatarVisual).prepare_mask(skeleton, robber_mask_on)
	var mask := PlayerBalaclava.fit_to_avatar(model, skeleton)
	mask.set_mask(robber_mask_on)
	return mask


func bind_vehicle_hitboxes(seated_skeleton: Skeleton3D) -> void:
	_damage_hitboxes.bind_skeleton(seated_skeleton)
	_damage_hitboxes.set_hitboxes_active(true)


func standing_capsule_for_exit() -> CapsuleShape3D:
	var capsule := _collision_shape().shape.duplicate() as CapsuleShape3D
	capsule.height = STANDING_HEIGHT
	return capsule


func end_vehicle_drive(feet: Vector3, yaw: float) -> void:
	_vehicle_session = null
	global_position = feet
	rotation = Vector3(0, yaw, 0)
	_look_yaw = yaw
	_look_pitch = _spawn_camera_rotation.x
	_set_crouching(false)
	force_update_transform()
	camera.position = _standing_camera_position
	_apply_camera_pose(_look_pitch)
	camera.make_current()
	_collision_shape().set_deferred(&"disabled", false)
	_damage_hitboxes.bind_skeleton(_skeleton)
	_damage_hitboxes.set_hitboxes_active(true)
	interaction_ray.enabled = true
	_body_model.show()
	if loot_carrier != null and loot_carrier.worn_duffel != null:
		loot_carrier.worn_duffel.show()
	interaction_prompt.hide()
	if interaction_crosshair != null:
		interaction_crosshair.visible = not _is_pistol_drawn()
	reset_physics_interpolation()


func _request_interaction() -> void:
	interaction_ray.force_raycast_update()
	var target: Node3D = interaction_ray.get_collider() as Node3D
	var network_world: NetworkWorld = _network_world()
	if network_world != null and _is_network_active():
		network_world.request_interaction(target)
		return
	server_interact(target)


func server_interact(target: Node3D) -> void:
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
		var result: Variant = target.call("interact", self)
		if _animated_avatar != null and result == true and not _is_pistol_drawn():
			if target.get_parent() is AuirelRearDoors:
				_animated_avatar.cue_gesture(&"OpenDoor")
			elif target is LooseCashPickup or target is AuirelJewelryPickup:
				_animated_avatar.cue_gesture(&"PickUp")
			elif target is AuirelAmbientActor or target is AuirelDetective or target is AuirelAccountant:
				_animated_avatar.cue_gesture(&"Talk", 1.8)


func open_dealer_shop(vendor: Node3D) -> bool:
	var shop := get_parent().get_node_or_null("DealerShop") as DealerShop
	return _is_local_player and shop != null and shop.open_for(self, vendor)


func set_interaction_menu_open(open: bool) -> void:
	if _interaction_menu_open == open:
		return
	_interaction_menu_open = open
	if open:
		_interaction_menu_start_pitch = _look_pitch
		_interaction_menu_target_pitch = _look_pitch
		if is_instance_valid(_pistol):
			_pistol.cancel_trigger()
	else:
		_look_pitch = _interaction_menu_start_pitch
		_apply_camera_pose(_look_pitch)


func set_interaction_menu_focus(point: Vector3) -> void:
	var offset := point - camera.global_position
	_interaction_menu_target_pitch = clampf(atan2(offset.y, Vector2(offset.x, offset.z).length()), -MAX_LOOK_PITCH, MAX_LOOK_PITCH)


func owns_weapon(kind: PistolWeapon.Kind) -> bool:
	return _owned_weapons.has(kind)


func buy_weapon(kind: PistolWeapon.Kind, price: int) -> bool:
	if not multiplayer.is_server() or _is_dead or owns_weapon(kind) or price <= 0 or pocket_cash < price or pistol_mount == null:
		return false
	var scene: PackedScene = WEAPON_VIEWS[kind]
	var weapon := scene.instantiate() as PistolWeapon
	if not equip_pistol(weapon, true):
		weapon.free()
		return false
	pocket_cash -= price
	return true


func equip_pistol(weapon: PistolWeapon, animate_switch: bool = false) -> bool:
	if not multiplayer.is_server() or _is_dead or not is_instance_valid(weapon):
		return false
	if pistol_mount == null or _owned_weapons.has(weapon.kind):
		return false
	_owned_weapons[weapon.kind] = weapon
	weapon_inventory_mask |= 1 << weapon.kind
	weapon.hit_confirmed.connect(_on_pistol_hit)
	weapon.shot_fired.connect(_on_avatar_weapon_fired)
	if weapon.kind == PistolWeapon.Kind.REVOLVER:
		weapon.ammo_changed.connect(_on_revolver_ammo_changed)
	if animate_switch and is_instance_valid(_pistol) and _pistol.has_animated_stow():
		_select_weapon(weapon)
	else:
		if animate_switch:
			_weapon_raise = 0.0
		_draw_weapon(weapon, null, animate_switch)
	if weapon.kind == PistolWeapon.Kind.PISTOL:
		pistol_equipped.emit()
	show_interaction_message(("%s  ·  [T] Модули" if weapon.get_available_modules() else "%s equipped") % weapon.display_name)
	return true


func _holster_weapon() -> void:
	if _reload_after_smoking != null:
		_reload_after_smoking.kill()
		_reload_after_smoking = null
	if not is_instance_valid(_pistol):
		return
	if _pistol.stowed.is_connected(_finish_weapon_stow):
		_pistol.stowed.disconnect(_finish_weapon_stow)
	_weapon_after_stow = null
	_pistol.hide()
	pistol_mount.restore_weapon_shadows()
	_stop_weapon(_pistol)
	_pistol = null
	_robber_fire_time = -1.0
	_body_shot_age = 1.0
	weapon_reload_time = -1.0
	weapon_reload_empty = false
	_visual_reload_time = -1.0


func _stop_weapon(weapon: PistolWeapon) -> void:
	if weapon.is_active():
		var state := weapon.capture_travel_state()
		weapon.deactivate()
		weapon.restore_travel_state(state)


func _draw_weapon(weapon: PistolWeapon, saved: PistolWeapon.TravelState = null, animate: bool = false) -> void:
	if weapon == _pistol and weapon.is_active():
		return
	_holster_weapon()
	weapon_switch_phase = WeaponSwitch.RAISING if animate else WeaponSwitch.READY
	if not animate:
		_weapon_raise = 1.0
	pistol_mount.mount_weapon(weapon, _weapon_raise)
	weapon.activate(self)
	if saved != null:
		weapon.restore_travel_state(saved)
	if weapon is HK416Weapon:
		(weapon as HK416Weapon).time_since_sprint = _time_since_sprint
	_pistol = weapon
	equipped_weapon_kind = weapon.kind
	if weapon.kind in PistolWeapon.PRIMARY_ORDER:
		preferred_primary_kind = weapon.kind
		selected_weapon_slot = QuickSlot.RIFLE
	else:
		preferred_sidearm_kind = weapon.kind
		selected_weapon_slot = QuickSlot.SIDEARM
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
	elif _pistol is GlockWeapon:
		glock_modules = _pistol.get_module_mask()
		_set_body_glock_modules(glock_modules)


func _set_body_glock_modules(mask: int) -> void:
	if _body_glock == null:
		return
	var light := _body_glock.get_node_or_null(^"UnderbarrelFlashlight") as Node3D
	if light != null:
		light.visible = (mask & HK416Model.Module.FLASHLIGHT) != 0
	var sup := _body_glock.get_node_or_null(^"Suppressor") as Node3D
	if sup != null:
		sup.visible = (mask & HK416Model.Module.SUPPRESSOR) != 0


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


func server_select_quick_slot(request: int) -> void:
	if not multiplayer.is_server() or _is_dead or _restart_input_blocked:
		return
	if request == QuickSlot.SMOKE_ACTION:
		_use_inventory_smoke()
		return
	if grenade_throw_phase in [GrenadeThrow.WINDUP, GrenadeThrow.FOLLOW_THROUGH]:
		return
	var current := _equipment_selection()
	var selection := _requested_equipment(request, current)
	if selection == current or selection.x < 0:
		return
	if grenade_throw_phase != GrenadeThrow.IDLE:
		grenade_throw_phase = GrenadeThrow.IDLE
	if selection.x == QuickSlot.RIFLE:
		preferred_primary_kind = selection.y as PistolWeapon.Kind
	elif selection.x == QuickSlot.SIDEARM:
		preferred_sidearm_kind = selection.y as PistolWeapon.Kind
	elif selection.x == QuickSlot.GRENADES:
		grenade_kind = selection.y
		if current.x == QuickSlot.GRENADES:
			return
	selected_weapon_slot = selection.x
	if is_instance_valid(_pistol) and _pistol.has_animated_stow() and _is_pistol_drawn():
		var next := _weapon_in_slot(selected_weapon_slot)
		if is_instance_valid(next):
			_select_weapon(next)
			return
	if weapon_switch_phase == WeaponSwitch.LOWERING:
		return # The newest selection is used when the current weapon leaves view.
	if is_instance_valid(_pistol):
		# Cancel queued fire and reloading while retaining the old view for the
		# lowering animation and preserving the completed magazine state.
		_stop_weapon(_pistol)
		weapon_switch_phase = WeaponSwitch.LOWERING
	else:
		_draw_selected_weapon(true)


func _equipment_selection() -> Vector2i:
	match selected_weapon_slot:
		QuickSlot.RIFLE:
			return Vector2i(QuickSlot.RIFLE, preferred_primary_kind)
		QuickSlot.SIDEARM:
			return Vector2i(QuickSlot.SIDEARM, preferred_sidearm_kind)
		QuickSlot.GRENADES:
			return Vector2i(QuickSlot.GRENADES, grenade_kind)
		_:
			return Vector2i(selected_weapon_slot, -1)


func _requested_equipment(request: int, current: Vector2i) -> Vector2i:
	match request:
		SCROLL_NEXT, SCROLL_PREVIOUS:
			return _scroll_equipment(current, 1 if request == SCROLL_NEXT else -1)
		QuickSlot.HANDS:
			return Vector2i(QuickSlot.HANDS, -1)
		QuickSlot.RIFLE, QuickSlot.SIDEARM:
			var order := PistolWeapon.PRIMARY_ORDER if request == QuickSlot.RIFLE else PistolWeapon.SIDEARM_ORDER
			var preferred := preferred_primary_kind if request == QuickSlot.RIFLE else preferred_sidearm_kind
			var start := order.find(preferred) + 1 if current.x == request else 0
			for offset: int in order.size():
				var kind: PistolWeapon.Kind = order[posmod(start + offset, order.size())]
				if owns_weapon(kind):
					return Vector2i(request, kind)
		QuickSlot.GRENADES:
			if grenade_count() > 0:
				var kind := grenade_kind
				if current.x == QuickSlot.GRENADES or grenade_stock[kind] == 0:
					kind = _next_stocked_grenade()
				return Vector2i(QuickSlot.GRENADES, kind)
	return Vector2i(-1, -1)


func _scroll_equipment(current: Vector2i, step: int) -> Vector2i:
	var available: Array[Vector2i] = []
	for kind: PistolWeapon.Kind in PistolWeapon.PRIMARY_ORDER:
		if owns_weapon(kind):
			available.append(Vector2i(QuickSlot.RIFLE, kind))
	for kind: PistolWeapon.Kind in PistolWeapon.SIDEARM_ORDER:
		if owns_weapon(kind):
			available.append(Vector2i(QuickSlot.SIDEARM, kind))
	available.append(Vector2i(QuickSlot.HANDS, -1))
	for kind: int in 3:
		if grenade_stock[kind] > 0:
			available.append(Vector2i(QuickSlot.GRENADES, kind))
	var index := available.find(current)
	return available[posmod(index + step, available.size())]


func _weapon_in_slot(slot: int) -> PistolWeapon:
	if slot == QuickSlot.RIFLE:
		return _owned_weapons.get(preferred_primary_kind)
	if slot == QuickSlot.SIDEARM:
		return _owned_weapons.get(preferred_sidearm_kind)
	return null


func _advance_weapon_switch(delta: float) -> void:
	match weapon_switch_phase:
		WeaponSwitch.LOWERING:
			_weapon_raise = move_toward(_weapon_raise, 0.0, delta / WEAPON_LOWER_TIME)
			if _weapon_raise <= 0.0 and multiplayer.is_server():
				_draw_selected_weapon(true)
		WeaponSwitch.RAISING:
			_weapon_raise = move_toward(_weapon_raise, 1.0, delta / WEAPON_DRAW_TIME)
			if _weapon_raise >= 1.0 and multiplayer.is_server():
				weapon_switch_phase = WeaponSwitch.READY
		WeaponSwitch.READY:
			_weapon_raise = move_toward(_weapon_raise, 1.0, delta / WEAPON_DRAW_TIME)


func _draw_selected_weapon(animate: bool) -> void:
	var next := _weapon_in_slot(selected_weapon_slot)
	if is_instance_valid(next):
		_draw_weapon(next, next.capture_travel_state(), animate)
	else:
		_holster_weapon()
		if selected_weapon_slot != 3 or grenade_count() == 0:
			selected_weapon_slot = 0
		weapon_switch_phase = WeaponSwitch.READY
		_update_pistol_presentation(0.0)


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
			var weapon_scene: PackedScene = WEAPON_VIEWS[state.kind]
			equip_pistol(weapon_scene.instantiate() as PistolWeapon)
	_pistol.restore_travel_state(state)


func capture_travel_weapon() -> PistolWeapon.TravelState:
	if _is_dead or not is_instance_valid(_pistol) or not _pistol.is_active():
		return null
	return _pistol.capture_travel_state()


func capture_travel_inventory() -> Dictionary:
	var weapons: Array[PistolWeapon.TravelState] = []
	if not _is_dead:
		for weapon: PistolWeapon in _owned_weapons.values():
			weapons.append(weapon.capture_travel_state())
	return {"weapons": weapons, "slot": selected_weapon_slot, "sidearm": preferred_sidearm_kind, "primary": preferred_primary_kind,
		"joints": joint_stock, "cigars": cigar_stock,
		"preferred": preferred_smoke_kind, "grenades": grenade_stock, "grenade_kind": grenade_kind,
		"robber_mask": robber_mask_on and not _is_dead,
		"auirel_wallet": pocket_cash if starting_pocket_cash > 0 else _auirel_wallet}


func restore_travel_inventory(inventory: Dictionary, level: Node) -> void:
	robber_mask_on = inventory.get("robber_mask", false)
	if _balaclava != null:
		_balaclava.set_mask(robber_mask_on)
	_auirel_wallet = inventory.get("auirel_wallet", -1)
	if starting_pocket_cash > 0 and _auirel_wallet >= 0:
		pocket_cash = _auirel_wallet
	for weapon: PistolWeapon.TravelState in inventory.get("weapons", []):
		restore_travel_weapon(weapon, level)
	grenade_stock = inventory.get("grenades", Vector3i.ZERO)
	grenade_kind = inventory.get("grenade_kind", GrenadeModel.Kind.FRAG)
	selected_weapon_slot = inventory.get("slot", selected_weapon_slot)
	var primary: int = inventory.get("primary", PistolWeapon.Kind.AR15)
	if primary in PistolWeapon.PRIMARY_ORDER and owns_weapon(primary as PistolWeapon.Kind):
		preferred_primary_kind = primary as PistolWeapon.Kind
	var sidearm: int = inventory.get("sidearm", PistolWeapon.Kind.PISTOL)
	if selected_weapon_slot == 5:
		selected_weapon_slot = QuickSlot.SIDEARM # Older travel snapshots used a separate revolver slot.
		sidearm = PistolWeapon.Kind.REVOLVER
	if sidearm in PistolWeapon.SIDEARM_ORDER and owns_weapon(sidearm as PistolWeapon.Kind):
		preferred_sidearm_kind = sidearm as PistolWeapon.Kind
	_draw_selected_weapon(false)
	joint_stock = inventory.get("joints", 0)
	cigar_stock = inventory.get("cigars", 0)
	preferred_smoke_kind = inventory.get("preferred", 3)


func unequip_pistol(weapon: PistolWeapon) -> void:
	if _owned_weapons.get(weapon.kind) != weapon:
		return
	_owned_weapons.erase(weapon.kind)
	weapon_inventory_mask &= ~(1 << weapon.kind)
	weapon.hit_confirmed.disconnect(_on_pistol_hit)
	weapon.shot_fired.disconnect(_on_avatar_weapon_fired)
	if weapon.kind == PistolWeapon.Kind.REVOLVER:
		weapon.ammo_changed.disconnect(_on_revolver_ammo_changed)
		revolver_ammo = 0
	if weapon.kind == preferred_sidearm_kind:
		for kind: PistolWeapon.Kind in PistolWeapon.SIDEARM_ORDER:
			if owns_weapon(kind):
				preferred_sidearm_kind = kind
				break
	if weapon.kind == preferred_primary_kind:
		for kind: PistolWeapon.Kind in PistolWeapon.PRIMARY_ORDER:
			if owns_weapon(kind):
				preferred_primary_kind = kind
				break
	if selected_weapon_slot in [QuickSlot.RIFLE, QuickSlot.SIDEARM] and _weapon_in_slot(selected_weapon_slot) == null:
		selected_weapon_slot = QuickSlot.HANDS
	if _pistol == weapon:
		_holster_weapon()
		_draw_selected_weapon(false)


func _on_revolver_ammo_changed(rounds: int, _capacity: int) -> void:
	revolver_ammo = rounds


func _on_avatar_weapon_fired(origin: Vector3) -> void:
	robber_fire_serial += 1
	weapon_shot.emit(origin)


func _request_weapon_reload() -> void:
	var world := _network_world()
	if world != null and _is_network_active():
		world.request_weapon_reload()
	else:
		server_reload_weapon()


func server_reload_weapon() -> void:
	if not multiplayer.is_server() or _restart_input_blocked or _interaction_menu_open or not _can_fire_weapon():
		return
	if _reload_after_smoking != null and _reload_after_smoking.is_running():
		return
	if _smoke_state == SmokingVisual.HAND:
		var weapon := _pistol
		server_taunt(_smoke_kind, SmokingVisual.MOUTH)
		_reload_after_smoking = create_tween()
		_reload_after_smoking.tween_interval(SmokingVisual.HANDOFF_TIME)
		_reload_after_smoking.tween_callback(func() -> void:
			_reload_after_smoking = null
			if _pistol == weapon and not _restart_input_blocked and not _interaction_menu_open and _can_fire_weapon():
				weapon.reload()
		)
	else:
		_pistol.reload()


func _on_pistol_hit(body_part: String) -> void:
	show_interaction_message("Hit %s" % body_part)


func apply_weapon_damage(damage: float, body_part: String) -> void:
	if not multiplayer.is_server() or _is_dead:
		return
	_update_health_after_damage(_injuries.damage_health(_health, damage, body_part))
	if _is_network_active():
		var world := _network_world()
		if world != null:
			_rpc_blast_health.rpc(world.round_generation, _health)


func apply_vehicle_impact(damage: float, launch: Vector3, source: StreetCar = null) -> void:
	if not multiplayer.is_server() or _is_dead or is_instance_valid(_vehicle_session):
		return
	apply_weapon_damage(damage, "collision")
	if _vehicle_tumbling():
		return
	if _death_tween != null:
		_death_tween.kill()
		_death_tween = null
	if not _is_dead and loot_carrier != null:
		loot_carrier.drop()
		loot_carrier.release_worn_duffel()
	if is_instance_valid(_safe_carrier):
		_safe_carrier.release_carrier(self)
	if is_instance_valid(_dragged_corpse):
		_dragged_corpse.stop_drag()
	if _impact_ragdoll == null:
		_impact_ragdoll = HumanoidRagdoll.new()
		_impact_ragdoll.name = "Ragdoll"
		add_child(_impact_ragdoll)
	_handle_fire_release()
	_holster_weapon()
	if _character_animation_player != null:
		_character_animation_player.pause()
	for aim: PistolBodyAim in [_body_pistol_aim, _body_ar15_aim, _body_revolver_aim]:
		if is_instance_valid(aim):
			aim.active = false
	_collision_shape().set_deferred(&"disabled", true)
	interaction_ray.enabled = false
	interaction_prompt.hide()
	_impact_ragdoll.tumble(launch, source)
	_vehicle_fall_time = 2.1


func _vehicle_tumbling() -> bool:
	return is_instance_valid(_impact_ragdoll) and _impact_ragdoll.is_active()


func _update_vehicle_tumble(delta: float) -> void:
	if _is_local_player:
		var target := _impact_ragdoll.tumble_center() + Vector3.UP * 0.50
		camera.global_position = camera.global_position.lerp(target, minf(delta * 14.0, 1.0))
	if _is_dead:
		return
	_vehicle_fall_time -= delta
	if _vehicle_fall_time > 0.0:
		return
	var feet := _impact_ragdoll.recovery_position(self)
	if not feet.is_finite():
		_vehicle_fall_time = 0.35
		return
	_impact_ragdoll.stop()
	global_position = feet
	velocity = Vector3.ZERO
	_set_crouching(false)
	camera.position = _standing_camera_position
	_collision_shape().set_deferred(&"disabled", false)
	_damage_hitboxes.set_hitboxes_active(true)
	interaction_ray.enabled = true
	_draw_selected_weapon(false)
	reset_physics_interpolation()
	_restart_input_blocked = true


@rpc("authority", "call_remote", "reliable")
func _rpc_blast_health(generation: int, health: float) -> void:
	var world := _network_world()
	if world != null and world.round_generation == generation and not _is_dead:
		_update_health_after_damage(health)


func _update_health_after_damage(health: float) -> void:
	if _animated_avatar != null and health > 0.0 and health < _health:
		_animated_avatar.cue_gesture(&"HitReact")
	_health = health
	if _is_local_player:
		_damage_feedback.pulse()
	health_changed.emit(_health, maximum_health)
	if _health <= 0.0:
		_die()


func restore_health(health: float) -> void:
	_health = clampf(health, 0.0, maximum_health)
	health_changed.emit(_health, maximum_health)


func play_zombie_hit_feedback(damage: float, _attacker_pos: Vector3 = Vector3.ZERO) -> void:
	if not _is_local_player or ZOMBIE_HIT_STREAMS.is_empty():
		return
	if _melee_hit_audio == null:
		_melee_hit_audio = AudioStreamPlayer.new()
		_melee_hit_audio.name = "MeleeHitAudio"
		_melee_hit_audio.bus = &"SFX"
		add_child(_melee_hit_audio)
	var heavy := damage >= 25.0
	_melee_hit_audio.stream = ZOMBIE_HIT_STREAMS[randi() % ZOMBIE_HIT_STREAMS.size()]
	_melee_hit_audio.volume_db = 1.5 if heavy else -1.0
	_melee_hit_audio.pitch_scale = randf_range(0.86, 0.95) if heavy else randf_range(0.94, 1.07)
	_melee_hit_audio.play()


func toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	flashlight_toggled.emit(flashlight_on)
	_update_shoulder_flashlight(_is_pistol_drawn() and _is_local_player)
	if _flashlight_audio == null and camera != null:
		_flashlight_audio = AudioStreamPlayer.new()
		_flashlight_audio.stream = load("res://assets/audio/zombie/flashlight_click.wav") as AudioStream
		_flashlight_audio.bus = &"SFX"
		_flashlight_audio.volume_db = -4.0
		add_child(_flashlight_audio)
	if _flashlight_audio != null and _flashlight_audio.stream != null:
		_flashlight_audio.play()


func _has_active_weapon_flashlight(drawn: bool) -> bool:
	return drawn and is_instance_valid(_pistol) and (_pistol.get_module_mask() & HK416Model.Module.FLASHLIGHT) != 0


func _update_shoulder_flashlight(show_hands: bool) -> void:
	if not allow_shoulder_flashlight or not _is_local_player or camera == null:
		if is_instance_valid(_shoulder_flashlight):
			_shoulder_flashlight.visible = false
		if is_instance_valid(_flashlight_spill):
			_flashlight_spill.visible = false
		return
	if _shoulder_flashlight == null:
		_shoulder_flashlight = SpotLight3D.new()
		_shoulder_flashlight.name = "ShoulderFlashlight"
		_shoulder_flashlight.light_color = Color(0.95, 0.97, 1.0)
		_shoulder_flashlight.light_energy = 4.6
		_shoulder_flashlight.light_size = 0.045
		_shoulder_flashlight.shadow_enabled = true
		_shoulder_flashlight.shadow_bias = 0.03
		_shoulder_flashlight.spot_range = 18.0
		_shoulder_flashlight.spot_attenuation = 1.15
		_shoulder_flashlight.spot_angle = 27.0
		_shoulder_flashlight.spot_angle_attenuation = 1.55
		_shoulder_flashlight.position = Vector3(0.14, -0.10, -0.12)
		camera.add_child(_shoulder_flashlight)
	if _flashlight_spill == null:
		_flashlight_spill = OmniLight3D.new()
		_flashlight_spill.name = "FlashlightSpill"
		_flashlight_spill.light_color = Color(0.86, 0.92, 1.0)
		_flashlight_spill.light_energy = 0.34
		_flashlight_spill.light_cull_mask = PlayerViewLayers.FIRST_PERSON
		_flashlight_spill.omni_range = 1.1
		_flashlight_spill.omni_attenuation = 2.0
		_flashlight_spill.shadow_enabled = false
		_flashlight_spill.position = Vector3(0.06, -0.06, -0.18)
		camera.add_child(_flashlight_spill)
	_flashlight_spill.visible = flashlight_on and not _is_dead
	var use_shoulder := flashlight_on and not _is_dead and not _has_active_weapon_flashlight(show_hands)
	_shoulder_flashlight.visible = use_shoulder
	if use_shoulder and show_hands and is_instance_valid(_pistol):
		# Follow weapon recoil/sway subtly when armed with a gun lacking rail light.
		_shoulder_flashlight.position = Vector3(0.11, -0.11, -0.12)
		_shoulder_flashlight.basis = pistol_mount.basis
	else:
		_shoulder_flashlight.position = Vector3(0.11, -0.11, -0.12)
		_shoulder_flashlight.basis = Basis.IDENTITY


func _die() -> void:
	if is_instance_valid(_vehicle_session):
		_vehicle_session.force_exit()
	_handle_fire_release()
	_clear_smoking()
	if is_instance_valid(_dragged_corpse):
		_dragged_corpse.stop_drag()
	if _is_dead:
		return
	_is_dead = true
	grenade_throw_phase = GrenadeThrow.IDLE
	_grenade_screen.clear()
	if multiplayer.is_server():
		_holster_weapon()
		selected_weapon_slot = 0
		weapon_switch_phase = WeaponSwitch.READY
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
	if _animated_avatar != null and not _vehicle_tumbling():
		_play_character_animation(&"Death", 1.0, 0.06)
	elif _body_model != null and not _vehicle_tumbling():
		_death_tween = create_tween()
		_death_tween.set_parallel()
		_death_tween.tween_property(_body_model, "rotation_degrees:x", -78.0, 0.45)
	player_died.emit()


func _collision_shape() -> CollisionShape3D:
	return get_node("CollisionShape3D") as CollisionShape3D


func _is_valid_interaction_target(target: Node3D) -> bool:
	if not is_instance_valid(target) or global_position.distance_to(target.global_position) > 3.5:
		return false
	interaction_ray.force_raycast_update()
	return interaction_ray.get_collider() == target


func server_throw(released: bool = false) -> void:
	if not multiplayer.is_server() or _is_dead or _restart_input_blocked:
		return
	if selected_weapon_slot == 3:
		if not _is_grenade_ready():
			return
		if released:
			if grenade_throw_phase == GrenadeThrow.PULLING_PIN:
				_grenade_release_requested = true
			elif grenade_throw_phase == GrenadeThrow.PRIMED:
				grenade_throw_phase = GrenadeThrow.WINDUP
		elif grenade_throw_phase == GrenadeThrow.IDLE:
			grenade_throw_phase = GrenadeThrow.PULLING_PIN
	elif not released and loot_carrier != null:
		loot_carrier.drop(true)


func _request_throw(released: bool = false) -> void:
	var network_world: NetworkWorld = _network_world()
	if network_world != null and _is_network_active():
		network_world.request_throw(released)
	else:
		server_throw(released)


func grenade_count() -> int:
	return grenade_stock.x + grenade_stock.y + grenade_stock.z


func add_grenade(kind: int, price: int) -> bool:
	if not multiplayer.is_server() or _is_dead or kind < 0 or kind > 2 or price < 0:
		return false
	if pocket_cash < price:
		show_interaction_message("Need $%d in pocket cash" % price)
		return false
	pocket_cash -= price
	grenade_stock[kind] += 1
	if grenade_count() == 1:
		grenade_kind = kind
	show_interaction_message("%s grenade added to 4" % GrenadeModel.LABELS[kind])
	return true


func _next_stocked_grenade() -> int:
	for step: int in range(1, 4):
		var next := (grenade_kind + step) % 3
		if grenade_stock[next] > 0:
			return next
	return grenade_kind


func _is_grenade_ready() -> bool:
	return selected_weapon_slot == 3 and weapon_switch_phase == WeaponSwitch.READY and grenade_stock[grenade_kind] > 0 and _can_use_grenade_hand()


func _is_grenade_recovering() -> bool:
	return grenade_throw_phase == GrenadeThrow.FOLLOW_THROUGH and selected_weapon_slot in [0, 3] and _can_use_grenade_hand()


func _can_use_grenade_hand() -> bool:
	return not _is_dead and not _hands_occupied and not _safe_carrying and not is_instance_valid(_dragged_corpse) and not is_instance_valid(_packing_station)


func _update_grenade_hand() -> void:
	if not _is_grenade_ready() or _is_grenade_recovering() or _skeleton == null or _bone_right_hand < 0:
		if is_instance_valid(_grenade_hand):
			_grenade_hand.hide()
		return
	if _grenade_hand == null:
		_grenade_hand = BoneAttachment3D.new()
		_grenade_hand.bone_name = &"RightHand"
		_skeleton.add_child(_grenade_hand)
	if _held_grenade_kind != grenade_kind:
		if is_instance_valid(_held_grenade):
			_held_grenade.queue_free()
			_held_grenade.hide()
		_held_grenade = GrenadeModel.create(grenade_kind)
		_grenade_hand.add_child(_held_grenade)
		_held_grenade.transform = _held_grenade.wrist_pose(false).affine_inverse().scaled_local(Vector3.ONE * GrenadeModel.GAMEPLAY_SCALE)
		if _is_local_player:
			for part: GeometryInstance3D in _held_grenade.find_children("*", "GeometryInstance3D", true, false):
				part.layers = PlayerViewLayers.EXTERNAL_BODY
		_held_grenade_kind = grenade_kind
	var pin_time := 0.0
	match grenade_throw_phase:
		GrenadeThrow.PULLING_PIN:
			pin_time = minf(_grenade_pose_time, GrenadeModel.PIN_PULL_TIME)
		GrenadeThrow.PRIMED, GrenadeThrow.WINDUP:
			pin_time = GrenadeModel.PIN_PULL_TIME
	var clip := &"Idle" if grenade_throw_phase == GrenadeThrow.IDLE else &"PullPin"
	_held_grenade.sample(clip, pin_time)
	if not _grenade_pin_sound_played and pin_time >= GrenadeModel.PIN_SOUND_START_TIME:
		_grenade_pin_sound_played = true
		GrenadeModel.play_foley(_grenade_hand, GrenadeModel.PIN_PULL_SOUND, -3.0)
	_grenade_hand.show()


func _advance_grenade_throw(delta: float) -> void:
	if grenade_throw_phase == GrenadeThrow.IDLE:
		return
	_grenade_phase_time += delta
	if grenade_throw_phase == GrenadeThrow.FOLLOW_THROUGH:
		if _grenade_phase_time >= GRENADE_FOLLOW_THROUGH:
			grenade_throw_phase = GrenadeThrow.IDLE
		return
	if not _is_grenade_ready():
		grenade_throw_phase = GrenadeThrow.IDLE
		return
	if grenade_throw_phase == GrenadeThrow.PULLING_PIN:
		if _grenade_phase_time >= GrenadeModel.PIN_PULL_TIME:
			grenade_throw_phase = GrenadeThrow.WINDUP if _grenade_release_requested else GrenadeThrow.PRIMED
		return
	if grenade_throw_phase == GrenadeThrow.PRIMED:
		return
	if _grenade_phase_time < GRENADE_WINDUP:
		return
	var eye := camera.global_position
	var aim := -camera.global_basis.z
	_update_grenade_hand()
	# Launch from the visible release pose, swept back if geometry blocks the hand.
	var grip_pose := (camera.global_transform * _grenade_release_pose()).orthonormalized()
	var clearance := SphereShape3D.new()
	clearance.radius = GameGrenade.CLEARANCE_RADIUS
	var cast := PhysicsShapeQueryParameters3D.new()
	cast.shape = clearance
	cast.transform.origin = eye
	cast.collision_mask = GameGrenade.FLIGHT_MASK
	var exclusions := GameGrenade.vehicle_chassis(self)
	exclusions.append(get_rid())
	cast.exclude = exclusions
	var space := get_world_3d().direct_space_state
	if not space.intersect_shape(cast, 1).is_empty():
		grenade_throw_phase = GrenadeThrow.IDLE
		show_interaction_message("Need room to throw")
		return
	cast.motion = grip_pose.origin - eye
	var sweep := space.cast_motion(cast)
	grip_pose.origin = eye + cast.motion * sweep[0]
	var direction := (aim + camera.global_basis.y * GameGrenade.THROW_LIFT).normalized()
	var throw_speed := GameGrenade.CROUCHED_THROW_SPEED if is_crouching else GameGrenade.THROW_SPEED
	var launch_velocity := direction * throw_speed + velocity * 0.88
	var kind := grenade_kind
	grenade_throw_phase = GrenadeThrow.FOLLOW_THROUGH
	grenade_stock[kind] -= 1
	if grenade_stock[kind] == 0:
		grenade_kind = _next_stocked_grenade()
	if grenade_count() == 0:
		selected_weapon_slot = 0
	var world := _network_world()
	if world != null:
		world.launch_grenade(kind, grip_pose, launch_velocity, owner_peer_id)
	else:
		_grenade_serial += 1
		GameGrenade.spawn(get_parent(), _grenade_serial, kind, grip_pose, launch_velocity, self)


func apply_grenade_flash(strength: float) -> void:
	if not multiplayer.is_server() or _is_dead:
		return
	if _is_local_player:
		_grenade_screen.show_flash(strength)
	elif _is_network_active():
		_rpc_grenade_flash.rpc_id(owner_peer_id, strength)


@rpc("authority", "call_remote", "reliable")
func _rpc_grenade_flash(strength: float) -> void:
	if _is_local_player:
		_grenade_screen.show_flash(clampf(strength, 0.0, 1.0))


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
	if is_instance_valid(_vehicle_session):
		_vehicle_session.force_exit()
	set_interaction_menu_open(false)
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
	robber_mask_on = false
	robber_fire_serial = 0
	_robber_fire_time = -1.0
	_body_shot_age = 1.0
	weapon_reload_time = -1.0
	weapon_reload_empty = false
	_visual_reload_time = -1.0
	if _balaclava != null:
		_balaclava.set_mask(false)
	if _animated_avatar != null:
		_animated_avatar.reset_animation_state()
	pocket_cash = 0
	grenade_stock = Vector3i.ZERO
	grenade_kind = GrenadeModel.Kind.FRAG
	grenade_throw_phase = GrenadeThrow.IDLE
	_grenade_screen.clear()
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
	glock_modules = 0
	m1911_modules = 0
	flashlight_on = true
	flashlight_toggled.emit(true)
	vector_modules = 0
	mp5_modules = 0
	revolver_ammo = 0
	revolver_pose = Vector4i.ZERO
	preferred_sidearm_kind = PistolWeapon.Kind.PISTOL
	preferred_primary_kind = PistolWeapon.Kind.AR15
	selected_weapon_slot = 0
	weapon_switch_phase = WeaponSwitch.READY
	_weapon_raise = 1.0
	_spawn_transform = spawn
	if multiplayer.is_server():
		server_reset_to_spawn()
	global_transform = spawn
	velocity = Vector3.ZERO
	_corpse_grip_weight = 0.0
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
	grenade_throw_phase = GrenadeThrow.IDLE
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
	_weapon_sprint_weight = 0.0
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
