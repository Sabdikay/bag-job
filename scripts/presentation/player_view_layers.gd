class_name PlayerViewLayers
extends RefCounted

## Body meshes hidden by the owner's camera still appear in mirrors and cast shadows.
const EXTERNAL_BODY := 1 << 19
const FIRST_PERSON := 1 << 18
const UPPER_BODY := 1 << 17


static func set_head_layer(model: Node3D, layer_mask: int) -> void:
	if model is PlayerAvatarVisual:
		for mesh: MeshInstance3D in (model as PlayerAvatarVisual).external_only_meshes:
			if is_instance_valid(mesh):
				mesh.layers = layer_mask
		return
	const HEAD_MESH_NAMES: Array[StringName] = [
		&"CH_Head", &"CH_Eyes", &"CH_Hair", &"CH_Cap", &"CH_Face", &"CH_BalaclavaUp", &"CH_BalaclavaDown"
	]
	for mesh_name: StringName in HEAD_MESH_NAMES:
		var mesh := model.find_child(String(mesh_name), true, false) as GeometryInstance3D
		if mesh != null:
			mesh.layers = layer_mask


static func set_upper_body_layer(model: Node3D, layer_mask: int) -> void:
	if model is PlayerAvatarVisual:
		var visual := model as PlayerAvatarVisual
		for mesh: MeshInstance3D in visual.upper_body_meshes:
			if is_instance_valid(mesh):
				mesh.layers = layer_mask
		if is_instance_valid(visual.hands_mesh):
			visual.hands_mesh.layers = layer_mask
		if is_instance_valid(visual.wrist_accessory):
			visual.wrist_accessory.layers = layer_mask
		return
	for mesh_name: String in ["CH_TrackTop", "CH_Sweater", "CH_Hands", "CH_Hoodie", "CH_Hood", "CH_Vest",
			"CH_Chain", "CH_Jacket", "CH_Henley", "CH_Watch"]:
		var mesh := model.find_child(mesh_name, true, false) as GeometryInstance3D
		if mesh != null:
			mesh.layers = layer_mask



static func weapon_holder(effect: Node) -> CharacterBody3D:
	var holder := effect.get_parent()
	while holder != null and not holder is CharacterBody3D:
		holder = holder.get_parent()
	return holder as CharacterBody3D


## The owner projects from the view weapon. Other players project from the body weapon.
static func uses_weapon_view(effect: Node, holder: CharacterBody3D) -> bool:
	var camera := holder.get_node_or_null(^"Camera3D") as Camera3D if holder != null else null
	return camera == null or camera.current == camera.is_ancestor_of(effect)
