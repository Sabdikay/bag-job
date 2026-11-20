extends CanvasLayer
## Red screen-edge hit flash, visible only to the damaged local player.

var _shade: ColorRect
var _strength: float = 0.0
var _hold: float = 0.0


func _ready() -> void:
	layer = 4
	_shade = ColorRect.new()
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
 vec2 p = abs(UV - vec2(0.5));
 float edge = smoothstep(0.28, 0.52, max(p.x, p.y));
 float grain = 0.92 + 0.08 * sin(UV.x * 47.0 + sin(UV.y * 31.0));
 // Clear aiming center, with a broad red border and darker corners.
 float corners = smoothstep(0.40, 0.68, length(p));
 COLOR = vec4(mix(vec3(0.65, 0.008, 0.015), vec3(0.25, 0.0, 0.008), corners),
              edge * grain * strength);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	_shade.material = material
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func pulse() -> void:
	_strength = minf(_strength + 0.8, 0.95)
	_hold = 0.12
	(_shade.material as ShaderMaterial).set_shader_parameter("strength", _strength)


func clear() -> void:
	_strength = 0.0
	_hold = 0.0
	(_shade.material as ShaderMaterial).set_shader_parameter("strength", 0.0)


func _process(delta: float) -> void:
	if _hold > 0.0:
		_hold = maxf(_hold - delta, 0.0)
	else:
		_strength = move_toward(_strength, 0.0, delta * 0.7)
	(_shade.material as ShaderMaterial).set_shader_parameter("strength", _strength)
