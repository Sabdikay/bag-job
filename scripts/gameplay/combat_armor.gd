class_name CombatArmor
extends Node

@export_range(0, 100, 0.1) var armor_rating: float = 60.0
@export_range(0, 1000, 0.1) var max_armor_durability: float = 100.0
@export var carrier_mesh: Mesh
var armor_durability: float
var chest: DamageHitbox
var visual: MeshInstance3D
var surface: TriangleMesh
var faces: PackedVector3Array


func _ready() -> void:
	reset()
	var controller := get_parent().get_node("DamageHitboxes") as HumanoidHitboxController
	chest = controller.get_hitbox_by_part("upper_torso")
	var shape := chest.get_node("Shape") as CollisionShape3D
	var bounds := shape.shape.get_debug_mesh().get_aabb()
	visual = MeshInstance3D.new()
	visual.name = "Vest"
	visual.mesh = carrier_mesh
	chest.add_child(visual)
	visual.position = bounds.get_center()
	visual.scale = bounds.size * 0.5
	surface = visual.mesh.generate_triangle_mesh()
	faces = visual.mesh.get_faces()
	controller.armor = self


func reset() -> void:
	armor_durability = max_armor_durability


func integrity() -> float:
	return clampf(armor_durability / max_armor_durability, 0.0, 1.0) if max_armor_durability > 0.0 else 0.0
