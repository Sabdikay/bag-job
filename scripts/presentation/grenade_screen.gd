extends CanvasLayer
## Separate layers for opaque smoke and a single flash that fades out.

var _smoke: ColorRect
var _flash: ColorRect
var _flash_fade: Tween


func _ready() -> void:
	layer = 4
	_smoke = _screen_rect(Color(0.63, 0.66, 0.65, 0))
	_flash = _screen_rect(Color(0.96, 0.97, 0.93, 0))


func _physics_process(delta: float) -> void:
	var actor := get_parent() as CharacterBody3D
	if not actor._is_local_player:
		return
	var density := GrenadeBurst.density_at(actor, actor.camera.global_position)
	_smoke.color.a = move_toward(_smoke.color.a, density * 0.98, delta * 5.0)


func show_flash(strength: float) -> void:
	if _flash_fade != null and _flash_fade.is_running():
		_flash_fade.kill()
	_flash.color.a = maxf(_flash.color.a, strength)
	_flash_fade = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	_flash_fade.tween_interval(strength * 0.44)
	_flash_fade.tween_property(_flash, "color:a", 0.0, lerpf(0.30, 3.1, strength))


func clear() -> void:
	if _flash_fade != null:
		_flash_fade.kill()
	_flash.color.a = 0.0
	_smoke.color.a = 0.0


func _screen_rect(tint: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = tint
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(rect)
	return rect
