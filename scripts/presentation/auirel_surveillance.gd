extends Area3D

@export var player: CharacterBody3D

@onready var _views: Array[SubViewport] = [$ShowroomView, $RearExitView]
@onready var _refresh_timer: Timer = $RefreshTimer
@onready var _continuous_updates: bool = RenderingServer.get_current_rendering_method() == "mobile"


func _ready() -> void:
	# Start the Mobile render passes in the corridor before the doorway.
	$MobileApproach.disabled = not _continuous_updates


func _on_body_entered(body: Node3D) -> void:
	if body == player:
		if _continuous_updates:
			# Intermittent 3D passes in Mobile change the parent view's lighting
			# on CCTV frames. Keep the render passes consistent inside the room.
			_set_view_updates(SubViewport.UPDATE_ALWAYS)
		else:
			_refresh_views()
			_refresh_timer.start()


func _on_body_exited(body: Node3D) -> void:
	if body == player:
		_refresh_timer.stop()
		_set_view_updates(SubViewport.UPDATE_DISABLED)


func _refresh_views() -> void:
	_set_view_updates(SubViewport.UPDATE_ONCE)


func _set_view_updates(mode: SubViewport.UpdateMode) -> void:
	for view: SubViewport in _views:
		view.render_target_update_mode = mode
