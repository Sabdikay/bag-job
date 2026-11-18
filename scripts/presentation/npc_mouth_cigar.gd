extends Node
## Hands-free cigar for the boss's authored cash and conversation gestures.

@export var mouth_position := Vector3(0.015, 0.097, 0.116)
var _prop: SmokingProp


func _ready() -> void:
	var skeleton := get_parent().find_child("Skeleton3D", true, false) as Skeleton3D
	var attachment := BoneAttachment3D.new()
	attachment.name = "BossCigarMouth"
	attachment.bone_name = &"Head"
	skeleton.add_child(attachment)
	_prop = preload("res://scenes/objects/smoking_cigar.tscn").instantiate() as SmokingProp
	attachment.add_child(_prop)
	_prop.position = mouth_position
	_prop.rotation_degrees.x = 100.0
	_prop.set_lit(true)


func _process(_delta: float) -> void:
	_prop.set_lit(not get_parent().is_dead() and not get_parent().is_knocked_out())
