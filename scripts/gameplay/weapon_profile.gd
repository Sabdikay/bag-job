class_name WeaponProfile
extends Resource
## All values are gameplay tuning in HP and dimensionless game units.

@export var weapon_id: StringName
@export var caliber: String
@export_range(0, 500, 0.1, "or_greater") var base_damage: float = 20.0
@export_range(0, 100, 0.1) var armor_penetration: float = 20.0
@export_range(0, 100, 0.1, "or_greater") var armor_damage: float = 8.0
@export_range(0, 200, 0.1, "suffix:m") var falloff_start: float = 10.0
@export_range(0.1, 200, 0.1, "suffix:m") var falloff_end: float = 60.0
@export_range(0, 1, 0.01) var distant_health_multiplier: float = 1.0
