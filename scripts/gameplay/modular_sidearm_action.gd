class_name ModularSidearmAction
extends "res://scripts/gameplay/sidearm_action.gd"

const COMMON_MODULES := HK416Model.Module.SUPPRESSOR | HK416Model.SIDE_MODULES

@export var suppressor_path: NodePath = ^"Model/Barrel/Suppressor"
@export var extended_magazine_capacity := 0

@onready var reflex := get_node_or_null(^"Model/Slide/ReflexSight") as ReflexSight
@onready var suppressor := get_node(suppressor_path) as Node3D
@onready var suppressed_tip := suppressor.get_node(^"Tip") as Marker3D
@onready var flashlight: Node3D = $Model/Frame/AccessoryMount/UnderbarrelFlashlight
@onready var laser: Node3D = $Model/Frame/AccessoryMount/UnderbarrelLaser
@onready var extended_magazine := get_node_or_null(^"Model/Magazine/ExtendedMagazine") as Node3D
@onready var _extension: float = $Muzzle.position.z - to_local(suppressed_tip.global_position).z
@onready var _stock_capacity := magazine_size
var _stock_magazine: MeshInstance3D


func _ready() -> void:
	if extended_magazine != null:
		# Keep the imported node as the pivot targeted by the reload animation.
		var pivot := extended_magazine.get_parent() as MeshInstance3D
		_stock_magazine = MeshInstance3D.new()
		_stock_magazine.name = "StockMagazine"
		_stock_magazine.mesh = pivot.mesh
		pivot.mesh = null
		pivot.add_child(_stock_magazine)
	super._ready()


func get_available_modules() -> int:
	var optic := HK416Model.Module.REFLEX if reflex != null else 0
	var magazine := HK416Model.Module.EXTENDED_MAGAZINE if extended_magazine != null else 0
	return COMMON_MODULES | optic | magazine


func get_module_mask() -> int:
	var optic := HK416Model.Module.REFLEX if reflex != null and reflex.visible else 0
	var muzzle_module := HK416Model.Module.SUPPRESSOR if suppressor.visible else 0
	var side_module := HK416Model.Module.FLASHLIGHT if flashlight.visible else 0
	if laser.visible:
		side_module = HK416Model.Module.LASER
	var magazine := HK416Model.Module.EXTENDED_MAGAZINE if has_extended_magazine() else 0
	return optic | muzzle_module | side_module | magazine


func set_modules(mask: int) -> void:
	var use_reflex := (mask & HK416Model.Module.REFLEX) != 0
	var use_suppressor := (mask & HK416Model.Module.SUPPRESSOR) != 0
	if reflex != null and reflex.visible != use_reflex:
		reflex.visible = use_reflex
		reflex.project_shot_direction(Vector3.ZERO)
	if suppressor.visible != use_suppressor:
		suppressor.visible = use_suppressor
		if use_suppressor:
			_flash.clear()
	var use_flashlight := (mask & HK416Model.Module.FLASHLIGHT) != 0
	laser.visible = not use_flashlight and (mask & HK416Model.Module.LASER) != 0
	flashlight.visible = use_flashlight
	var use_extended := (mask & HK416Model.Module.EXTENDED_MAGAZINE) != 0
	if extended_magazine != null and extended_magazine.visible != use_extended:
		_set_magazine(use_extended)


func has_extended_magazine() -> bool:
	return extended_magazine != null and extended_magazine.visible


func _set_magazine(use_extended: bool) -> void:
	if is_reloading():
		_reloading = false
		anim.stop()
		anim.play(&"Idle")
		anim.advance(0.0)
	extended_magazine.visible = use_extended
	_stock_magazine.visible = not use_extended
	magazine_size = extended_magazine_capacity if use_extended else _stock_capacity
	ammo = mini(ammo, magazine_size)
	ammo_changed.emit(ammo, magazine_size)


func get_muzzle_extension() -> float:
	return _extension if suppressor.visible else 0.0


func get_aim_transform() -> Transform3D:
	var aim := super.get_aim_transform()
	aim.origin -= aim.basis.z * get_muzzle_extension()
	return aim


func _on_flash(shot: Transform3D) -> void:
	if not suppressor.visible:
		super._on_flash(shot)


func _magazine_contact() -> Vector3:
	return super._magazine_contact() + (Vector3(0, -0.026, 0.005) if has_extended_magazine() else Vector3.ZERO)
