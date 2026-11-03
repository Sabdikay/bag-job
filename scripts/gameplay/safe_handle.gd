class_name SafeHandle
extends Area3D
## Interaction surface that forwards intent to its owning safe.


func interact(actor: CharacterBody3D) -> bool:
	var safe := get_parent() as CarryableSafe
	if safe == null:
		safe = get_parent().get_parent() as CarryableSafe
	if safe == null:
		return false
	return safe.request_handle(actor, self)


func get_prompt() -> String:
	return "E — Grab safe handle"
