class_name SMGModel
extends AnimatedWeaponModel

const OPTICS := HK416Model.Module.HOLOGRAPHIC | HK416Model.Module.REFLEX | HK416Model.Module.SCOPE_2X
const MUZZLES := HK416Model.Module.FLASH_HIDER | HK416Model.Module.SUPPRESSOR
const STANDARD_MODULES := OPTICS | HK416Model.Module.FOREGRIP | HK416Model.Module.SUPPRESSOR
const RIFLE_LOCOMOTION := preload("res://assets/characters/cool_guy/ar15_locomotion.tres")
const HK416_POSE := preload("res://assets/weapons/hk416/grip_pose.gd")

static var vertical_grip_fingers := _load_vertical_grip_fingers()

@export var folding_sights: NodePath
@onready var muzzle: Marker3D = $Muzzle
@onready var stock_muzzle_position := muzzle.position
@onready var _iron_sight: Marker3D = $IronSight
@onready var _mechanical_sight := _iron_sight.position
@onready var _left_grip: Marker3D = $LeftHandGrip
@onready var _handguard_grip := _left_grip.transform
@onready var scope: MagnifiedSight = $Scope2X/Ocular
@onready var _flash_hider := get_node_or_null(^"FlashHider") as Node3D
@onready var _sights := get_node_or_null(folding_sights) as Node3D if not folding_sights.is_empty() else null
@onready var _side_flashlight := get_node_or_null(^"AccessoryMounts/Side/SideFlashlight") as Node3D
@onready var _side_laser := get_node_or_null(^"AccessoryMounts/LeftRail/SideLaser") as Node3D

var available_modules := STANDARD_MODULES
var module_mask := 0


func _ready() -> void:
	if _flash_hider != null:
		available_modules |= HK416Model.Module.FLASH_HIDER
	if _side_flashlight != null:
		available_modules |= HK416Model.Module.FLASHLIGHT
	if _side_laser != null:
		available_modules |= HK416Model.Module.LASER


func set_modules(mask: int) -> void:
	mask &= available_modules
	if mask & HK416Model.Module.SCOPE_2X:
		mask = (mask & ~OPTICS) | HK416Model.Module.SCOPE_2X
	elif mask & HK416Model.Module.REFLEX:
		mask &= ~HK416Model.Module.HOLOGRAPHIC
	if mask & HK416Model.Module.FLASH_HIDER:
		mask &= ~HK416Model.Module.SUPPRESSOR
	if mask & HK416Model.Module.FLASHLIGHT:
		mask &= ~HK416Model.Module.LASER
	if module_mask == mask:
		return
	module_mask = mask
	var optic := mask & OPTICS
	var muzzle_module := mask & MUZZLES
	var has_grip := bool(mask & HK416Model.Module.FOREGRIP)
	$MountParts/HolographicSight.visible = optic == HK416Model.Module.HOLOGRAPHIC
	$Lens.visible = optic == HK416Model.Module.HOLOGRAPHIC
	$ReflexSight.visible = optic == HK416Model.Module.REFLEX
	$Scope2X.visible = optic == HK416Model.Module.SCOPE_2X
	if _sights != null:
		_sights.visible = optic == 0
	$MountParts/VerticalForegrip.visible = has_grip
	$Suppressor.visible = muzzle_module == HK416Model.Module.SUPPRESSOR
	if _flash_hider != null:
		_flash_hider.visible = muzzle_module == HK416Model.Module.FLASH_HIDER
	if _side_flashlight != null:
		_side_flashlight.visible = bool(mask & HK416Model.Module.FLASHLIGHT)
	if _side_laser != null:
		_side_laser.visible = bool(mask & HK416Model.Module.LASER)
	match optic:
		HK416Model.Module.HOLOGRAPHIC: _iron_sight.position = $Lens.position
		HK416Model.Module.REFLEX: _iron_sight.position = $ReflexSight.transform * $ReflexSight/Lens.position
		HK416Model.Module.SCOPE_2X: _iron_sight.position = $Scope2X.transform * scope.position
		_: _iron_sight.position = _mechanical_sight
	match muzzle_module:
		HK416Model.Module.SUPPRESSOR: muzzle.position = $Suppressor.transform * $Suppressor/Tip.position
		HK416Model.Module.FLASH_HIDER: muzzle.position = _flash_hider.transform * $FlashHider/Tip.position
		_: muzzle.position = stock_muzzle_position
	_left_grip.transform = $VerticalGripPose.transform if has_grip else _handguard_grip


static func _load_vertical_grip_fingers() -> Dictionary[StringName, Transform3D]:
	var fingers: Dictionary[StringName, Transform3D] = {}
	var idle := RIFLE_LOCOMOTION.get_animation(&"Idle")
	for track in idle.get_track_count():
		if idle.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var path := idle.track_get_path(track)
		var bone_name := path.get_subname(0)
		if not bone_name.begins_with("Left") or not (bone_name.ends_with("Proximal") or bone_name.ends_with("Intermediate")
				or bone_name.ends_with("Distal") or bone_name.ends_with("Metacarpal")):
			continue
		var position_track := idle.find_track(path, Animation.TYPE_POSITION_3D)
		var bone_rotation: Quaternion = idle.track_get_key_value(track, 0)
		var bone_position: Vector3 = idle.track_get_key_value(position_track, 0)
		fingers[bone_name] = Transform3D(Basis(bone_rotation), bone_position) * HK416_POSE.OFFSETS.get(bone_name, Transform3D.IDENTITY)
	return fingers
