class_name AuirelFurnitureLayout
extends Node3D

signal jewelry_collection_requested(pickup: AuirelJewelryPickup, actor: CharacterBody3D)

const DECK_HEIGHTS := {
	"case_entry": 0.78,
	"case_necklace_tower": 0.94,
	"case_ring_island": 0.83,
	"case_signature": 0.79,
	"case_wall": 0.84,
	"case_window": 0.54,
}

@export var playable: bool = false


func _ready() -> void:
	if not playable:
		return
	for group: Node3D in [$Showroom, $Office, $ManagerOffice]:
		for model: Node3D in group.get_children():
			var asset := model.scene_file_path.get_file().get_basename()
			if asset not in ["auirel_office_safe", "wall_clock", "wall_board"]:
				_make_movable(group, model, asset)


func _make_movable(group: Node3D, model: Node3D, asset: String) -> void:
	var mesh := model.get_child(0) as MeshInstance3D
	assert(mesh != null, "Auirel furniture GLBs must contain a local mesh.")
	var visual_transform := Transform3D(Basis.from_scale(model.scale), Vector3.ZERO)
	var bounds := visual_transform * mesh.transform * mesh.get_aabb()
	var case_body: AuirelDisplayCase
	var body: AuirelMovableFurniture
	var glass_bounds := AABB()
	if DECK_HEIGHTS.has(asset):
		case_body = AuirelDisplayCase.new()
		body = case_body
		var deck: float = (DECK_HEIGHTS[asset] + 0.02) * model.scale.y
		glass_bounds = bounds
		glass_bounds.position.y = deck
		glass_bounds.size.y = bounds.end.y - deck
		bounds.size.y = deck - bounds.position.y
	else:
		body = AuirelMovableFurniture.new()
	var label := "display case" if case_body != null else asset.replace("_", " ")
	body.name = model.name
	body.position = model.position
	body.rotation = model.rotation
	body.configure(label, bounds)
	if case_body != null:
		case_body.configure_weight(glass_bounds.size)
	model.name = "%sVisual" % model.name
	group.add_child(body)
	model.reparent(body, false)
	model.name = "Model"
	model.transform = visual_transform
	if case_body != null:
		case_body.configure_display(model, glass_bounds)
		case_body.jewelry_collection_requested.connect(jewelry_collection_requested.emit)
