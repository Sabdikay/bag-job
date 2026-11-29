@tool
class_name AuirelBreakableWindow
extends StaticBody3D

signal disturbed(origin: Vector3)

@export var pane_width: float = 3.516:
	set(value):
		pane_width = value
		if is_node_ready():
			_resize_pane()

var broken: bool = false

@onready var _pane: MeshInstance3D = $Pane
@onready var _collision: CollisionShape3D = $Collision


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("blast_glass")
	_resize_pane()


func get_glass_collision() -> CollisionShape3D:
	return _collision


func _resize_pane() -> void:
	var pane_mesh := _pane.mesh as BoxMesh
	pane_mesh.size.x = pane_width
	var pane_shape := _collision.shape as BoxShape3D
	pane_shape.size.x = pane_width


func interact(_actor: CharacterBody3D) -> bool:
	if not break_glass():
		return false
	disturbed.emit(_pane.global_position + global_basis.z * 0.32)
	return true


func get_prompt() -> String:
	return "E — Break window"


func break_glass(blast_origin: Vector3 = Vector3.INF) -> bool:
	if broken or not multiplayer.is_server() or not is_multiplayer_authority():
		return false
	broken = true
	_pane.hide()
	_collision.set_deferred("disabled", true)
	collision_layer = 0
	AuirelGlassShards.burst(self, _collision, clampi(roundi(pane_width * 22.0), 16, 72), blast_origin)
	return true
