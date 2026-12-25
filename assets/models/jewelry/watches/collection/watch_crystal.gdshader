shader_type spatial;
// clean glass: adds only its Fresnel reflection, so nothing behind it is dimmed
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;
uniform sampler2D studio : filter_linear_mipmap, repeat_enable;
uniform float strength = 0.32;
void fragment() {
	vec3 n = normalize(NORMAL);
	float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 5.0);
	vec3 d = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	vec2 uv = vec2(atan(d.x, -d.z) / TAU, acos(clamp(d.y, -1.0, 1.0)) / PI);
	ALBEDO = min(textureLod(studio, uv, 3.5).rgb, vec3(4.0)) * f * strength;
}
