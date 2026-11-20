extends AuirelRearDoors

@export var panel_size := Vector2(1.69, 2.45)
@export var floor_gap: float = 0.045


func _ready() -> void:
	var panel := $LeftHinge/Panel as Node3D
	var collider := $LeftHinge/Collision as CollisionShape3D
	var shape := collider.shape as BoxShape3D
	var center := Vector3(panel_size.x * 0.5 + 0.014, panel_size.y * 0.5 + floor_gap, 0)
	_left.position.x = -center.x
	panel.position = center
	panel.scale = Vector3(panel_size.x, panel_size.y, 1)
	collider.position = center
	shape.size = Vector3(panel_size.x - 0.028, panel_size.y, 0.10)
	$LeftHinge/LowerHingeHardware.position.y = floor_gap + panel_size.y * 0.18
	$LeftHinge/UpperHingeHardware.position.y = floor_gap + panel_size.y * 0.82
	super._ready()
