extends AnimatableBody3D

@onready var _doors := get_parent() as AuirelRearDoors


func interact(actor: CharacterBody3D) -> bool:
	return _doors.request_toggle(actor)


func get_prompt() -> String:
	return _doors.get_prompt()
