class_name DamageCalculator
extends Resource

@export_range(0, 100, 0.1) var penetration_offset: float = 25.0
@export_range(0.1, 200, 0.1) var penetration_span: float = 50.0
@export_range(0, 1, 0.01) var minimum_multiplier: float = 0.06
@export_range(0, 1, 0.01) var distant_armor_multiplier: float = 0.45
@export var head_damage: float = 200.0
@export var arm_multiplier: float = 0.55
@export var leg_multiplier: float = 0.65
@export var debug_hits: bool = false


func apply_hit(target: Node, hit: WeaponHit) -> float:
	if not target.multiplayer.is_server() or (target.has_method("is_dead") and target.call("is_dead")):
		return 0.0
	var armor := target.get_node_or_null("Armor") as CombatArmor
	var rating := armor.armor_rating if armor != null else 0.0
	var integrity := armor.integrity() if armor != null else 0.0
	var profile := hit.weapon
	var falloff_end := maxf(profile.falloff_end, profile.falloff_start + 0.001)
	var distance_weight := smoothstep(profile.falloff_start, falloff_end, hit.distance)
	var factor := 1.0
	var damage := profile.base_damage * lerpf(1.0, profile.distant_health_multiplier, distance_weight)
	var wear := 0.0
	match hit.zone:
		&"head":
			damage = head_damage
		&"left_arm", &"right_arm":
			damage *= arm_multiplier
		&"left_leg", &"right_leg":
			damage *= leg_multiplier
		&"neck":
			damage *= hit.hitbox.get_damage_multiplier()
		_:
			if hit.covered and integrity > 0.0 and rating > 0.0:
				var score := clampf((profile.armor_penetration - rating * integrity + penetration_offset) / penetration_span, 0.0, 1.0)
				factor = score * score * (3.0 - 2.0 * score)
				damage *= lerpf(minimum_multiplier, 1.0, factor)
				var requested_wear := profile.armor_damage * lerpf(1.0, distant_armor_multiplier, distance_weight)
				wear = minf(armor.armor_durability, requested_wear)
				armor.armor_durability -= wear
	if debug_hits:
		print(("Weapon: %s | Hit Zone: %s | Distance: %.2f m | Base Damage: %.2f | Armor Rating: %.1f"
			+ " | Armor Integrity: %.1f%% | Penetration: %.1f | Penetration Factor: %.3f | Vest Wear: %.2f | Final Damage: %.2f") % [
			profile.resource_name, "vest" if hit.covered else String(hit.zone), hit.distance, profile.base_damage,
			rating, integrity * 100.0, profile.armor_penetration, factor, wear, damage])
	target.call("apply_weapon_damage", damage, String(hit.zone))
	if hit.zone in [&"left_leg", &"right_leg"] and target.has_signal("leg_hit"):
		target.emit_signal("leg_hit", hit)
	return damage
