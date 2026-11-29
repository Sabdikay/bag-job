class_name ReflexSight
extends Node3D

@onready var _lens: MeshInstance3D = $Lens


func project_shot_direction(direction: Vector3) -> void:
	_lens.set_instance_shader_parameter(&"shot_direction_world", direction)
