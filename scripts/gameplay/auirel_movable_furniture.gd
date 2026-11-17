class_name AuirelMovableFurniture
extends PhysicalFurniture


func configure(label: String, bounds: AABB) -> void:
	display_name = label
	collision_layer = 4 | 1
	collision_mask = 4 | 1
	var chair := label.ends_with("chair")
	mass = 8.0 if chair else clampf(bounds.get_volume() * 42.0, 8.0, 82.0)
	can_be_lifted = chair or bounds.size.length() <= 0.60
	throwable = can_be_lifted
	keep_upright = not can_be_lifted
	grip_strength_required = clampf(mass * 0.32, 4.0, 28.0)
	movement_resistance = clampf(0.75 + mass / 90.0, 0.85, 1.7)
	var box := BoxShape3D.new()
	box.size = bounds.size
	var collider := CollisionShape3D.new()
	collider.name = "Collision"
	collider.shape = box
	collider.position = bounds.get_center()
	add_child(collider)
