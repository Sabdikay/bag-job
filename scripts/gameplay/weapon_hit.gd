class_name WeaponHit
extends RefCounted

var weapon: WeaponProfile
var hitbox: DamageHitbox
var point: Vector3
var direction: Vector3
var distance: float
var zone: StringName
var covered: bool


func _init(profile: WeaponProfile, surface: Dictionary, shot_direction: Vector3, origin := Vector3.INF) -> void:
	weapon = profile
	hitbox = surface.collider as DamageHitbox
	point = surface.position
	direction = shot_direction.normalized()
	distance = origin.distance_to(point) if origin.is_finite() else 0.0
	zone = hitbox.body_part
	covered = surface.get("armor_covered", false)
