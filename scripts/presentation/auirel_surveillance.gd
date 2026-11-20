extends Area3D

@export var player: CharacterBody3D

@onready var _views: Array[SubViewport] = [$ShowroomView, $RearExitView]
@onready var _refresh_timer: Timer = $RefreshTimer


func _on_body_entered(body: Node3D) -> void:
	if body == player:
		_refresh_views()
		_refresh_timer.start()


func _on_body_exited(body: Node3D) -> void:
	if body == player:
		_refresh_timer.stop()


func _refresh_views() -> void:
	for view: SubViewport in _views:
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
