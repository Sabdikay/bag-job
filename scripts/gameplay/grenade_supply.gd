extends Node3D
## Free, repeatable practice stock in Test Room.


func _ready() -> void:
	for kind: int in GrenadeModel.LABELS.size():
		var offer := preload("res://scripts/gameplay/grenade_offer.gd").new() as Area3D
		offer.kind = kind
		offer.position = Vector3((kind - 1) * 0.39, 0.12, 0)
		add_child(offer)
