class_name HK416Model
extends AnimatedWeaponModel

enum Module {
	HOLOGRAPHIC = 1, FOREGRIP = 2, REFLEX = 4, SUPPRESSOR = 8,
	MUZZLE_BRAKE = 16, COMPENSATOR = 32, FLASH_HIDER = 64, ACOG = 128, SCOPE_2X = 256,
	ANGLED_GRIP = 512, HAND_STOP = 1024, EXTENDED_MAGAZINE = 2048, LASER = 4096, FLASHLIGHT = 8192,
}
const STANDARD := Module.HOLOGRAPHIC | Module.FOREGRIP
const OPTICS := Module.HOLOGRAPHIC | Module.REFLEX | Module.ACOG | Module.SCOPE_2X
const MUZZLES := Module.SUPPRESSOR | Module.MUZZLE_BRAKE | Module.COMPENSATOR | Module.FLASH_HIDER
const GRIPS := Module.FOREGRIP | Module.ANGLED_GRIP | Module.HAND_STOP
const SIDE_MODULES := Module.LASER | Module.FLASHLIGHT
const ALL_MODULES := OPTICS | MUZZLES | GRIPS | SIDE_MODULES | Module.EXTENDED_MAGAZINE

@export_flags("Holographic", "Foregrip", "Reflex", "Suppressor", "Muzzle Brake", "Compensator", "Flash Hider", "ACOG", "Scope 2X", "Angled Grip", "Hand Stop", "Extended Magazine", "Laser", "Flashlight")
var default_modules: int = STANDARD
@export var holographic_path := ^"Model/HolographicSight"
@export var foregrip_path := ^"Model/VerticalForegrip"
@export var stock_muzzle_path := ^"Model/MuzzleDevice"
@export var fixed_iron_sights := false
@export var inspection_mounts: Dictionary[StringName, Vector3] = {
	&"Muzzle": Vector3(-0.012, 0.105, -0.558),
	&"Optic": Vector3(-0.022, 0.142, -0.114),
	&"Side": Vector3(-0.044, 0.104, -0.383),
	&"Grip": Vector3(-0.014, 0.067, -0.302),
	&"Magazine": Vector3(-0.018, -0.119, -0.183),
}

@onready var _holographic := get_node(holographic_path) as MeshInstance3D
@onready var _foregrip := get_node_or_null(foregrip_path) as MeshInstance3D
@onready var _stock_muzzle := get_node(stock_muzzle_path) as Node3D if not stock_muzzle_path.is_empty() else null
@onready var _mechanical_sight: Vector3 = $IronSight.position
@onready var _handguard_grip: Transform3D = $LeftHandGrip.transform
@onready var _magazine: Node3D = $Model/MagazinePivot/Magazine
@onready var _extended_magazine := get_node_or_null(^"Model/MagazinePivot/ExtendedMagazine") as Node3D
@onready var _side_laser := get_node_or_null(^"SideLaser") as Node3D
@onready var _side_flashlight := get_node_or_null(^"SideFlashlight") as Node3D
@onready var _body_shot_audio := get_node_or_null(^"ShotAudio") as AudioStreamPlayer3D
@onready var _body_stock_gain := _body_shot_audio.volume_db if _body_shot_audio != null else 0.0
@onready var stock_muzzle_position: Vector3 = $Muzzle.position
var available_modules: int = ALL_MODULES
var module_mask := -1


func _ready() -> void:
	if _foregrip == null:
		available_modules &= ~GRIPS
	if _side_laser == null:
		available_modules &= ~Module.LASER
	if _side_flashlight == null:
		available_modules &= ~Module.FLASHLIGHT
	if _extended_magazine == null:
		available_modules &= ~Module.EXTENDED_MAGAZINE
	set_modules(default_modules)


func set_modules(mask: int) -> void:
	mask &= available_modules
	if mask & Module.SCOPE_2X:
		mask = (mask & ~OPTICS) | Module.SCOPE_2X
	elif mask & Module.ACOG:
		mask &= ~(Module.HOLOGRAPHIC | Module.REFLEX)
	elif mask & Module.REFLEX:
		mask &= ~Module.HOLOGRAPHIC
	if mask & Module.FLASH_HIDER:
		mask = (mask & ~MUZZLES) | Module.FLASH_HIDER
	elif mask & Module.COMPENSATOR:
		mask &= ~(Module.SUPPRESSOR | Module.MUZZLE_BRAKE)
	elif mask & Module.MUZZLE_BRAKE:
		mask &= ~Module.SUPPRESSOR
	if mask & Module.HAND_STOP:
		mask = (mask & ~GRIPS) | Module.HAND_STOP
	elif mask & Module.ANGLED_GRIP:
		mask &= ~Module.FOREGRIP
	if mask & Module.FLASHLIGHT:
		mask &= ~Module.LASER
	if module_mask == mask:
		return
	module_mask = mask
	var optic := mask & OPTICS
	var grip := mask & GRIPS
	var muzzle := mask & MUZZLES
	_holographic.visible = optic == Module.HOLOGRAPHIC
	$Lens.visible = optic == Module.HOLOGRAPHIC
	$ReflexSight.visible = optic == Module.REFLEX
	$ACOG.visible = optic == Module.ACOG
	$Scope2X.visible = optic == Module.SCOPE_2X
	$Model/FrontSight.visible = optic == 0 or fixed_iron_sights
	$Model/RearSight.visible = optic == 0 or fixed_iron_sights
	if _stock_muzzle != null:
		_stock_muzzle.visible = muzzle == 0
	$Suppressor.visible = muzzle == Module.SUPPRESSOR
	$MuzzleBrake.visible = muzzle == Module.MUZZLE_BRAKE
	$Compensator.visible = muzzle == Module.COMPENSATOR
	$FlashHider.visible = muzzle == Module.FLASH_HIDER
	if _side_laser != null:
		_side_laser.visible = bool(mask & Module.LASER)
	if _side_flashlight != null:
		_side_flashlight.visible = bool(mask & Module.FLASHLIGHT)
	if _extended_magazine != null:
		var extended := bool(mask & Module.EXTENDED_MAGAZINE)
		_magazine.visible = not extended
		_extended_magazine.visible = extended
	match muzzle:
		Module.SUPPRESSOR: $Muzzle.position = $Suppressor.transform * $Suppressor/Tip.position
		Module.MUZZLE_BRAKE: $Muzzle.position = $MuzzleBrake.transform * $MuzzleBrake/Tip.position
		Module.COMPENSATOR: $Muzzle.position = $Compensator.transform * $Compensator/Tip.position
		Module.FLASH_HIDER: $Muzzle.position = $FlashHider.transform * $FlashHider/Tip.position
		_: $Muzzle.position = stock_muzzle_position
	match optic:
		Module.HOLOGRAPHIC: $IronSight.position = $Lens.position
		Module.REFLEX: $IronSight.position = $ReflexSight.transform * $ReflexSight/Lens.position
		Module.ACOG: $IronSight.position = $ACOG.transform * $ACOG/Ocular.position
		Module.SCOPE_2X: $IronSight.position = $Scope2X.transform * $Scope2X/Ocular.position
		_: $IronSight.position = _mechanical_sight
	if _foregrip != null:
		_foregrip.visible = grip == Module.FOREGRIP
		$AngledForegrip.visible = grip == Module.ANGLED_GRIP
		$HandStop.visible = grip == Module.HAND_STOP
		match grip:
			Module.FOREGRIP: $LeftHandGrip.transform = $VerticalGripPose.transform
			Module.ANGLED_GRIP: $LeftHandGrip.transform = $AngledGripPose.transform
			Module.HAND_STOP: $LeftHandGrip.transform = $HandStopPose.transform
			_: $LeftHandGrip.transform = _handguard_grip


func play_body_shot(play_audio: bool) -> void:
	var flash_scale := HK416Weapon.get_muzzle_flash_scale(module_mask)
	if flash_scale > 0.0:
		($Muzzle/Flash as AR15MuzzleFlash).burst(flash_scale)
	if play_audio:
		HK416Weapon.configure_shot_audio(_body_shot_audio, _body_stock_gain, module_mask)
		_body_shot_audio.play()
