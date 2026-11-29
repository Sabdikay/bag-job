shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;

uniform float intensity = 1.0;

void fragment() {
	ALBEDO = vec3(0.004, 1.0, 0.055);
	EMISSION = ALBEDO * intensity;
	ALPHA = 0.55;
}
