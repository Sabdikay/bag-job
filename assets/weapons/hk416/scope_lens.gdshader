shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform int reticle_style : hint_enum("Objective", "Chevron", "Crosshair") = 1;
uniform sampler2D scope_view : source_color, filter_linear, repeat_disable;
uniform float scope_weight : hint_range(0.0, 1.0) = 0.0;
varying vec3 local_ray;

void vertex() {
	vec3 eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	local_ray = VERTEX - eye;
}

float chevron_distance(vec2 angle) {
	vec2 leg = vec2(0.012, -0.010);
	vec2 position = vec2(abs(angle.x), angle.y);
	float along = clamp(dot(position, leg) / dot(leg, leg), 0.0, 1.0);
	return length(position - leg * along) - 0.0011;
}

float crosshair_distance(vec2 angle) {
	vec2 axes = abs(angle);
	float long_axis = max(axes.x, axes.y);
	float arms = max(min(axes.x, axes.y) - 0.0009, max(long_axis - 0.021, 0.005 - long_axis));
	return min(arms, length(angle) - 0.0018);
}

void fragment() {
	float window_radius = length(UV * 2.0 - 1.0);
	if (window_radius > 1.0) {
		discard;
	}
	float rim = smoothstep(0.52, 1.0, window_radius);
	float grazing = 1.0 - abs(normalize(local_ray).z);
	vec3 glass = mix(vec3(0.055, 0.15, 0.14), vec3(0.21, 0.075, 0.09), grazing);
	float opacity = 0.06 + 0.12 * rim;
	float ink = 0.0;
	if (reticle_style != 0) {
		vec2 angle = local_ray.xy / max(-local_ray.z, 0.001);
		if (scope_weight > 0.0) {
			vec2 scope_angle = (UV * 2.0 - 1.0) * vec2(0.057, -0.057);
			angle = mix(angle, scope_angle, scope_weight);
			vec3 image = texture(scope_view, UV).rgb;
			glass = mix(glass, image * (1.0 - 0.23 * rim), scope_weight);
			opacity = mix(opacity, 1.0, scope_weight);
		}
		float stroke = reticle_style == 1 ? chevron_distance(angle) : crosshair_distance(angle);
		float aa = max(fwidth(stroke) * 0.65, 0.0002);
		ink = 1.0 - smoothstep(-aa, aa, stroke);
	} else {
		opacity += 0.14 + 0.23 * grazing;
	}
	ALBEDO = mix(glass, vec3(1.0, 0.009, 0.003), ink);
	ALPHA = mix(opacity, 0.98, ink);
}
