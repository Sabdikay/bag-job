@tool
class_name AuirelBreakableWindow
extends StaticBody3D

@export var pane_width: float = 3.516:
	set(value):
		pane_width = value
		if is_node_ready():
			_resize_pane()

var broken: bool = false

@onready var _pane: MeshInstance3D = $Pane
@onready var _collision: CollisionShape3D = $Collision


func _ready() -> void:
	_resize_pane()


func _resize_pane() -> void:
	var pane_mesh := _pane.mesh as BoxMesh
	pane_mesh.size.x = pane_width
	var pane_shape := _collision.shape as BoxShape3D
	pane_shape.size.x = pane_width


func interact(_actor: CharacterBody3D) -> bool:
	return break_glass()


func get_prompt() -> String:
	return "E — Break window"


func break_glass() -> bool:
	if broken or not multiplayer.is_server() or not is_multiplayer_authority():
		return false
	broken = true
	_pane.hide()
	_collision.set_deferred("disabled", true)
	collision_layer = 0
	AuirelGlassShards.burst(self, _collision, clampi(roundi(pane_width * 22.0), 16, 72))
	return true
