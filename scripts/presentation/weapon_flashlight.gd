extends SpotLight3D
## Chooses the owner's view light or the shared body light for each viewer.


func _ready() -> void:
	var attachment := get_parent() as Node3D
	attachment.visibility_changed.connect(_update_projection)
	_update_projection()


func _update_projection() -> void:
	visible = PlayerViewLayers.uses_weapon_view(self, PlayerViewLayers.weapon_holder(self))
