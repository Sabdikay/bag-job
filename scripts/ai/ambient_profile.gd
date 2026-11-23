extends Node3D
## A scene-authored role and ordered routine of AmbientStop markers.

@export var character: PackedScene
@export var role: StringName
@export var display_name: String
@export var walk_speed: float = 1.15
@export var body_height: float = 1.75
@export var body_radius: float = 0.31
@export var pedestrian: bool = false
@export var greeting: StringName = &"Wave"
@export var travel_speeds: Dictionary[StringName, float] = {}
@export var incident_actions: Array[StringName] = []
@export var authored_seat: StaticBody3D
