shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform bool dot_only = false;

varying vec3 local_ray;

void vertex() {
	vec3 eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	local_ray = VERTEX - eye;
}

void fragment() {
	if (!FRONT_FACING && !dot_only) {
		discard;
	}
	vec2 angle = local_ray.xy / max(-local_ray.z, 0.001);
	float radius = length(angle);
	float mark = radius - (dot_only ? 0.0032 : 0.0021);
	if (!dot_only) {
		float ring = abs(radius - 0.0175) - 0.00085;
		vec2 axes = abs(angle);
		float ticks = max(min(axes.x, axes.y) - 0.00085, abs(max(axes.x, axes.y) - 0.021) - 0.003);
		mark = min(mark, min(ring, ticks));
	}
	float aa = max(fwidth(mark) * 0.65, 0.0002);
	float ink = FRONT_FACING ? 1.0 - smoothstep(-aa, aa, mark) : 0.0;
	vec3 glass_color = vec3(0.09, 0.22, 0.23);
	float glass_opacity = 0.10;
	if (dot_only) {
		float grazing = 1.0 - abs(normalize(local_ray).z);
		glass_color = mix(vec3(0.06, 0.19, 0.19), vec3(0.24, 0.11, 0.16), grazing);
		glass_opacity = mix(0.08, 0.30, grazing * grazing);
	}
	vec3 reticle_color = dot_only ? vec3(1.0, 0.008, 0.003) : vec3(1.0, 0.055, 0.012);
	ALBEDO = mix(glass_color, reticle_color, ink);
	ALPHA = mix(glass_opacity, 0.98, ink);
}
