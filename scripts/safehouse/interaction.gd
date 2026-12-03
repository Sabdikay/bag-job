extends Area3D

signal used(actor: CharacterBody3D)

@export var label: String


func get_prompt() -> String:
	return "E — " + label


func interact(actor: CharacterBody3D) -> void:
	used.emit(actor)
