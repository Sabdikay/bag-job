extends SceneTree
## Headless acceptance check for the reusable match_burnt scene.
const SCENE := preload("res://scenes/objects/mouth_props/match_burnt.tscn")
# Each material specifies its albedo and normal map dimensions (0 means no map).
const PARTS := {
	"Body": {
		"M_Wood_Birch": [
			[
				256,
				1024
			],
			[
				256,
				1024
			]
		],
		"M_Char_match_burnt": [
			[
				1024,
				512
			],
			[
				0,
				0
			]
		],
		"M_Burnt": [
			[
				0,
				0
			],
			[
				256,
				256
			]
		]
	},
	"Head": {
		"M_Match_Black": [
			[
				256,
				256
			],
			[
				256,
				256
			]
		]
	}
}
const MINIMUM := Vector3(-0.00145668, -0.00108000, -0.00000000)
const MAXIMUM := Vector3(0.00160561, 0.00615664, 0.04924801)

func _initialize() -> void:
	_verify.call_deferred()

func _texture_size(texture: Texture2D) -> Array:
	return [texture.get_width(), texture.get_height()] if texture != null else [0, 0]

func _verify() -> void:
	var prop := SCENE.instantiate() as Node3D
	root.add_child(prop)
	var model := prop.get_node("Model") as Node3D
	var ok := prop.transform == Transform3D.IDENTITY and model.transform == Transform3D.IDENTITY and prop.get_script() == null
	var seen := {}
	var boxes: Array[AABB] = []
	for child in prop.find_children("*", "", true, false):
		ok = ok and child.get_script() == null and not (child is CollisionObject3D or child is CollisionShape3D)
		var mesh := child as MeshInstance3D
		if mesh == null:
			continue
		var key := String(mesh.name)
		if not PARTS.has(key) or seen.has(key) or mesh.mesh == null:
			ok = false
			continue
		seen[key] = true
		boxes.append(mesh.global_transform * mesh.get_aabb())
		var actual := {}
		for i in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(i) as BaseMaterial3D
			if material == null:
				ok = false
				continue
			actual[material.resource_name] = [_texture_size(material.albedo_texture), _texture_size(material.normal_texture)]
			ok = ok and material.normal_enabled == (material.normal_texture != null)
		ok = ok and actual == PARTS[key]
	ok = ok and seen.size() == PARTS.size() and not boxes.is_empty()
	if not boxes.is_empty():
		var bounds := boxes[0]
		for box in boxes:
			bounds = bounds.merge(box)
		# Retain the authored pivot and geometry to within 0.1 mm of the GLB.
		ok = ok and bounds.position.distance_to(MINIMUM) < 0.0001 and bounds.end.distance_to(MAXIMUM) < 0.0001
	prop.free()
	print("match_burnt smoke: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
