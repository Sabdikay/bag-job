class_name CombatArmor
extends Node

@export_range(0, 100, 0.1) var armor_rating: float = 60.0
@export_range(0, 1000, 0.1) var max_armor_durability: float = 100.0
@export var carrier_mesh: Mesh
static var _geometry_cache: Dictionary = {}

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
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chest.add_child(visual)
	visual.position = bounds.get_center()
	visual.scale = bounds.size * 0.5
	var cache_key := carrier_mesh.resource_path if carrier_mesh != null and not carrier_mesh.resource_path.is_empty() else str(carrier_mesh.get_instance_id())
	if not _geometry_cache.has(cache_key):
		_geometry_cache[cache_key] = {
			"surface": visual.mesh.generate_triangle_mesh(),
			"faces": visual.mesh.get_faces(),
		}
	var cached := _geometry_cache[cache_key] as Dictionary
	surface = cached["surface"] as TriangleMesh
	faces = cached["faces"] as PackedVector3Array
	controller.armor = self


func reset() -> void:
	armor_durability = max_armor_durability


func integrity() -> float:
	return clampf(armor_durability / max_armor_durability, 0.0, 1.0) if max_armor_durability > 0.0 else 0.0
