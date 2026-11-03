class_name DamageHitbox
extends Area3D
## Damage target volume. Weapons should raycast against collision layer 2.

@export_enum("head", "torso", "legs") var body_part: String = "torso"
@export var damage_multiplier: float = 1.0


func get_damage_multiplier() -> float:
	return damage_multiplier
