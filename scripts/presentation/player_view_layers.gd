class_name PlayerViewLayers
extends RefCounted

## Body meshes hidden by the owner's camera still appear in mirrors and cast shadows.
const EXTERNAL_BODY := 1 << 19
const FIRST_PERSON := 1 << 18


static func weapon_holder(effect: Node) -> CharacterBody3D:
	var holder := effect.get_parent()
	while holder != null and not holder is CharacterBody3D:
		holder = holder.get_parent()
	return holder as CharacterBody3D


## The owner projects from the view weapon. Other players project from the body weapon.
static func uses_weapon_view(effect: Node, holder: CharacterBody3D) -> bool:
	var camera := holder.get_node_or_null(^"Camera3D") as Camera3D if holder != null else null
	return camera == null or camera.current == camera.is_ancestor_of(effect)
