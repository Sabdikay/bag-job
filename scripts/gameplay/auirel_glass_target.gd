class_name AuirelGlassTarget
extends Area3D


func interact(_actor: CharacterBody3D) -> bool:
	return (get_parent() as AuirelDisplayCase).break_glass()


func get_prompt() -> String:
	return "E — Break glass"
