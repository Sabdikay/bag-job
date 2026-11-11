@tool
extends EditorScenePostImport
## Preserve imported textures and detail; cloth should not read as polished leather.

const CLOTH_MATERIALS: Array[String] = [
	"M_JacketNylon", "M_JacketRib", "M_JacketLining", "M_Shirt",
	"M_TieBlack", "M_Trousers", "M_CapCotton", "M_PrintWhite",
]


func _post_import(scene: Node) -> Object:
	var finishes: Dictionary = {}
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface: int in mesh_instance.mesh.get_surface_count():
			var original := mesh_instance.get_active_material(surface) as StandardMaterial3D
			if original == null or original.resource_name not in CLOTH_MATERIALS:
				continue
			if not finishes.has(original):
				var matte := original.duplicate() as StandardMaterial3D
				matte.roughness = maxf(original.roughness, 0.8)
				matte.metallic = 0.0
				matte.metallic_specular = 0.25
				matte.clearcoat_enabled = false
				finishes[original] = matte
			mesh_instance.set_surface_override_material(surface, finishes[original])
	return scene
