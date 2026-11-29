class_name BerettaWeapon
extends "res://scripts/gameplay/sidearm_weapon.gd"

@onready var _reflex_sightline: Marker3D = $Recoil/InspectionMounts/Optic


func get_ads_sight() -> Marker3D:
	# The ADS pose uses the rest sightline. The visible module follows the
	# slide, including the breech travel in Shoot and ReloadEmpty.
	return _reflex_sightline if _modular_action.reflex.visible else super.get_ads_sight()


func get_reflex_sight() -> ReflexSight:
	return _modular_action.reflex if _modular_action.reflex.visible else null
