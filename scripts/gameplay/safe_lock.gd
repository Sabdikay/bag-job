extends Area3D
## Front-facing interaction target for the safe's lock.

@onready var _safe: OpenableSafe = get_parent() as OpenableSafe


func interact(actor: CharacterBody3D) -> bool:
	return _safe.request_open(actor)


func get_prompt() -> String:
	return "E — Open safe" if _safe.opening_time == 0.0 else ""
