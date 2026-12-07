class_name DexVisual
extends AnimatedPlayerVisual
## Dex's wardrobe uses a matte fabric and softer skin highlights.


func _ready() -> void:
	super._ready()
	_soften_material(garment, 0.92, 0.12)
	_soften_material(find_child("CH_Hands", true, false) as MeshInstance3D, 0.68, 0.22)
