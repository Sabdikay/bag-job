class_name ZombieBioBarrel
extends StaticBody3D
## Shootable explosive biohazard drum using GrenadeBurst visuals and blast damage.

signal exploded(barrel: ZombieBioBarrel)

const MAX_HP: float = 32.0
const BLAST_RADIUS: float = 5.6
const ZOMBIE_MAX_DAMAGE: float = 280.0
const PLAYER_MAX_DAMAGE: float = 35.0

var hp: float = MAX_HP
var _exploded := false
var _visual: Node3D
var _collider: CollisionShape3D
var _beacon: OmniLight3D


func _ready() -> void:
	add_to_group(&"zombie_barrels")
	collision_layer = 1
	collision_mask = 0
	_visual = get_node_or_null(^"Model") as Node3D
	_collider = get_node_or_null(^"Shape") as CollisionShape3D
	_beacon = get_node_or_null(^"HazardGlow") as OmniLight3D


func on_bullet_hit(_point: Vector3, _direction: Vector3) -> void:
	if not multiplayer.is_server() or _exploded:
		return
	hp -= 20.0
	if hp <= 0.0:
		detonate()


func take_blast_damage(amount: float) -> void:
	if not multiplayer.is_server() or _exploded:
		return
	hp -= amount
	if hp <= 0.0:
		call_deferred(&"detonate")


func reset_barrel() -> void:
	hp = MAX_HP
	_exploded = false
	if _visual != null:
		_visual.show()
	if _beacon != null:
		_beacon.show()
	if _collider != null:
		_collider.set_deferred(&"disabled", false)
	collision_layer = 1


func detonate() -> void:
	if _exploded or not is_inside_tree():
		return
	_exploded = true
	if _visual != null:
		_visual.hide()
	if _beacon != null:
		_beacon.hide()
	if _collider != null:
		_collider.set_deferred(&"disabled", true)
	collision_layer = 0

	var center := global_position + Vector3.UP * 0.55
	var burst := GrenadeBurst.new()
	burst.kind = GrenadeModel.Kind.FRAG
	burst.vehicle_blast = true
	burst.position = get_parent().to_local(center) if get_parent() is Node3D else center
	get_parent().add_child(burst)

	_apply_blast(center)
	exploded.emit(self)


func _apply_blast(center: Vector3) -> void:
	var world := get_world_3d()
	for znode: Node in get_tree().get_nodes_in_group(&"zombies"):
		var zombie := znode as ZombieController
		if zombie == null or zombie.is_dead() or zombie.get_world_3d() != world:
			continue
		var dist := center.distance_to(zombie.global_position + Vector3.UP * 0.9)
		if dist <= BLAST_RADIUS:
			var falloff := 1.0 - smoothstep(0.6, BLAST_RADIUS, dist)
			zombie.apply_weapon_damage(ZOMBIE_MAX_DAMAGE * maxf(0.25, falloff), "blast")

	for other: Node in get_tree().get_nodes_in_group(&"zombie_barrels"):
		var barrel := other as ZombieBioBarrel
		if barrel == null or barrel == self or barrel._exploded or barrel.get_world_3d() != world:
			continue
		var dist := center.distance_to(barrel.global_position + Vector3.UP * 0.5)
		if dist <= BLAST_RADIUS * 0.85:
			barrel.take_blast_damage(60.0)

	var root_scene := get_tree().current_scene
	if root_scene != null:
		for child: Node in root_scene.get_children():
			if child is CharacterBody3D and not (child is ZombieController) and child.has_method("apply_weapon_damage"):
				var player := child as CharacterBody3D
				var dist := center.distance_to(player.global_position + Vector3.UP * 0.9)
				if dist <= 3.2:
					var falloff := 1.0 - smoothstep(0.4, 3.2, dist)
					player.call("apply_weapon_damage", PLAYER_MAX_DAMAGE * falloff, "blast")
