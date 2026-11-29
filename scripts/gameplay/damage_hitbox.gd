class_name DamageHitbox
extends Area3D
## Damage target volume. Weapons should raycast against collision layer 2.

@export var body_part: String = "upper_torso"
@export var damage_multiplier: float = 1.0
@export var bone_name: StringName = &""
@export var sub_part: String = ""

signal hit_registered(body_part: String, damage_multiplier: float)
signal hit_detailed(body_part: String, damage_multiplier: float, hit_position: Vector3, hit_normal: Vector3)

var ragdoll_shape: Shape3D
var ragdoll_shape_transform: Transform3D

var bone_index: int = -1
var local_transform: Transform3D = Transform3D.IDENTITY


func _ready() -> void:
	var collider := get_node("Shape") as CollisionShape3D
	ragdoll_shape = collider.shape
	ragdoll_shape_transform = collider.transform
	collision_layer = 2
	collision_mask = 0


func get_damage_multiplier() -> float:
	return damage_multiplier


func register_hit(impact_position: Vector3 = Vector3.ZERO, impact_normal: Vector3 = Vector3.UP, covered: bool = false) -> void:
	var part := "vest" if covered else body_part
	hit_registered.emit(part, damage_multiplier)
	hit_detailed.emit(part, damage_multiplier, impact_position, impact_normal)


func attach_impact_mark(mark: Node3D, world_position: Vector3, world_normal: Vector3, surface_offset: float = 0.003) -> void:
	if mark.get_parent() != null:
		mark.get_parent().remove_child(mark)
	add_child(mark)
	mark.global_position = world_position + world_normal * surface_offset
	var up := Vector3.RIGHT if absf(world_normal.dot(Vector3.UP)) > 0.95 else Vector3.UP
	mark.global_basis = Basis.looking_at(world_normal, up)
