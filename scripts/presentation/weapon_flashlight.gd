extends SpotLight3D
## Chooses the owner's view light or the shared body light for each viewer.


func _ready() -> void:
	var attachment := get_parent() as Node3D
	attachment.visibility_changed.connect(_update_projection)
	var holder := PlayerViewLayers.weapon_holder(self)
	if holder != null and holder.has_signal(&"flashlight_toggled"):
		holder.connect(&"flashlight_toggled", _on_holder_flashlight_toggled)
	_update_projection()


func _on_holder_flashlight_toggled(_enabled: bool) -> void:
	_update_projection()


func _update_projection() -> void:
	var holder := PlayerViewLayers.weapon_holder(self)
	var power := true
	if holder != null and "flashlight_on" in holder:
		power = bool(holder.get("flashlight_on"))
	visible = power and PlayerViewLayers.uses_weapon_view(self, holder)
