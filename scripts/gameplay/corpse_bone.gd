class_name CorpseBone
extends PhysicalBone3D
## Stable interaction target for the host-authoritative corpse drag path.

var ragdoll: Node3D


func get_prompt() -> String:
	return "E — Drag body" if ragdoll != null and ragdoll.is_active() else ""


func interact(actor: CharacterBody3D) -> bool:
	return ragdoll.try_drag(actor, self) if ragdoll != null else false
