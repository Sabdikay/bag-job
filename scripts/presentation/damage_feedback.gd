extends CanvasLayer
## Brief peripheral hit feedback for the local player only.

var _shade: ColorRect
var _strength: float = 0.0


func _ready() -> void:
	layer = 4
	_shade = ColorRect.new()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
 float edge = smoothstep(0.24, 0.68, length(UV - vec2(0.5)));
 COLOR = vec4(0.45, 0.015, 0.02, edge * strength);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	_shade.material = material
	add_child(_shade)


func pulse() -> void:
	_strength = 0.55


func clear() -> void:
	_strength = 0.0


func _process(delta: float) -> void:
	_strength = move_toward(_strength, 0.0, delta * 1.2)
	(_shade.material as ShaderMaterial).set_shader_parameter("strength", _strength)
