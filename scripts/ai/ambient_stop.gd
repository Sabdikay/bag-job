extends Marker3D
## Authored destination, facing direction, action and dwell for an ambient NPC.

@export var action: StringName = &"Idle"
@export var travel_action: StringName = &"Walk"
@export var seconds: float = 8.0
@export var line: String = ""
@export var seated: bool = false
