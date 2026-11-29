shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

instance uniform vec3 shot_direction_world = vec3(0.0);
varying flat vec3 lens_back;

void vertex() {
	lens_back = normalize(mat3(MODELVIEW_MATRIX) * vec3(0.0, 0.0, 1.0));
}

void fragment() {
	float grazing = 1.0 - abs(dot(NORMAL, VIEW));
	float sheen = pow(grazing, 1.85);
	vec3 coating = mix(vec3(0.21, 0.29, 0.054), vec3(0.56, 0.55, 0.14), sheen);
	float glass_alpha = mix(0.075, 0.34, sheen);

	// Each pixel samples the eye ray through the actual glass. Comparing ray
	// directions places the dot at optical infinity and clips it to the lens.
	vec3 shot_ray = mat3(VIEW_MATRIX) * shot_direction_world;
	float angle = length(cross(-VIEW, shot_ray));
	float aa = max(fwidth(angle) * 0.6, 0.00015);
	float visible_from_eye = step(0.0, dot(VIEW, lens_back)) * step(0.5, dot(-VIEW, shot_ray));
	float core = (1.0 - smoothstep(0.00245 - aa, 0.00245 + aa, angle)) * visible_from_eye;
	float halo = (1.0 - smoothstep(0.0022, 0.0062, angle)) * visible_from_eye * 0.24;
	float light = max(core, halo);
	ALPHA = light + glass_alpha * (1.0 - light);
	ALBEDO = mix(coating, vec3(1.35, 0.015, 0.008), light / ALPHA);
}
