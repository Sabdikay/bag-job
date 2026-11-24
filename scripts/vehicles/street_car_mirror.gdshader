shader_type spatial;
render_mode specular_schlick_ggx;

uniform bool live_view = false;
uniform sampler2D rear_view : source_color, filter_linear, repeat_disable;

void fragment() {
	vec2 face = UV * 2.0 - 1.0;
	float rim = dot(face, face);
	if (rim > 1.0) {
		discard;
	}
	ALBEDO = vec3(0.30, 0.34, 0.38);
	METALLIC = 0.94;
	ROUGHNESS = 0.16;

	if (rim > 0.92) {
		ALBEDO = vec3(0.046, 0.052, 0.056);
		METALLIC = 0.0;
		ROUGHNESS = 0.57;
	} else if (live_view) {
		vec3 image = texture(rear_view, vec2(1.0 - UV.x, UV.y)).rgb;
		ALBEDO = vec3(0.01);
		METALLIC = 0.0;
		EMISSION = image * vec3(0.77, 0.83, 0.91);
	}
}
