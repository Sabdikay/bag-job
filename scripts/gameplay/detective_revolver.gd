class_name DetectiveRevolver
extends RevolverWeapon
## Uses the shared weapon effects, ammo and hit tracing for an NPC-fired shot.

var clear_aim: Callable
var _shot_direction := Vector3.ZERO


func _ready() -> void:
	super._ready()
	shot_audio.unit_size = 9.0
	shot_audio.max_distance = 75.0
	shot_audio.max_polyphony = 2


func _on_revolver_shot(muzzle: Transform3D) -> void:
	if not clear_aim.is_valid():
		return
	_shot_direction = clear_aim.call(muzzle)
	if not _shot_direction.is_zero_approx():
		super._on_revolver_shot(muzzle)
	_shot_direction = Vector3.ZERO


func get_ballistic_transform(visible_muzzle: Transform3D) -> Transform3D:
	if _shot_direction.is_zero_approx():
		return super.get_ballistic_transform(visible_muzzle)
	return Transform3D(Basis.looking_at(_shot_direction), visible_muzzle.origin)


func _apply_character_damage(target: Node, hit: WeaponHit) -> void:
	target.call("apply_weapon_damage", 12.0 * hit.hitbox.get_damage_multiplier(), String(hit.zone))
