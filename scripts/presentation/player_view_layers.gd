class_name PlayerViewLayers
extends RefCounted

## Body meshes hidden by the owner's camera still appear in mirrors and cast shadows.
const EXTERNAL_BODY := 1 << 19
const FIRST_PERSON := 1 << 18


static func set_head_layer(model: Node3D, layer_mask: int) -> void:
	const HEAD_MESH_NAMES: Array[StringName] = [
		&"CH_Head", &"CH_Eyes", &"CH_Hair", &"CH_Cap", &"CH_Face", &"CH_BalaclavaUp", &"CH_BalaclavaDown"
	]
	for mesh_name: StringName in HEAD_MESH_NAMES:
		var mesh := model.find_child(String(mesh_name), true, false) as GeometryInstance3D
		if mesh != null:
			mesh.layers = layer_mask
