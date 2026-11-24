class_name AccountantWorkstation
extends StaticBody3D
## Chair and work surface use the coordinates authored for Type and Stamp.

const CHAIR_TRAVEL := 0.44

@onready var chair: AnimatableBody3D = $Chair


func _ready() -> void:
	var chair_mesh := $Model.find_child("Chair", true, false) as MeshInstance3D
	chair_mesh.reparent(chair, false)
	set_chair_pullback(1.0)
	_face_display_toward_chair()


func _face_display_toward_chair() -> void:
	# The GLB's display is on the outside of the monitor housing. Reuse its
	# material on the chair-facing side and match the old face to the bezel.
	var desk := $Model.find_child("Desk", true, false) as MeshInstance3D
	var display_surface := -1
	var backing: Material
	for surface: int in desk.mesh.get_surface_count():
		var material := desk.mesh.surface_get_material(surface)
		match material.resource_name:
			"M_Screen":
				display_surface = surface
			"M_BlackPlastic":
				backing = material
	if display_surface >= 0 and backing != null:
		$Display.material_override = desk.mesh.surface_get_material(display_surface)
		desk.set_surface_override_material(display_surface, backing)


func set_chair_pullback(amount: float) -> void:
	chair.position.z = -CHAIR_TRAVEL * amount
