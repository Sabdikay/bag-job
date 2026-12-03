shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.19, 289.17))) * 43826.84);
}

void fragment() {
	vec2 uv = UV;
	vec2 pane = vec2(uv.x + uv.y * 0.03, uv.y);
	float smoke = hash(floor(uv * vec2(36.0, 31.0)));
	float cloudy = sin(uv.x * 9.0 + cos(uv.y * 8.0)) * 0.12 + sin(uv.x * 19.0 + uv.y * 11.0) * 0.07;
	float towers = step(0.54 + hash(vec2(floor(uv.x * 10.0), 8.0)) * 0.38, uv.y);
	vec2 cells = uv * vec2(59.0, 31.0);
	vec2 edges = abs(fract(cells) - 0.5);
	float offices = step(0.965, hash(floor(cells))) * (1.0 - step(0.15, edges.x)) * (1.0 - step(0.19, edges.y));
	vec3 sky = vec3(0.08, 0.205, 0.33) * (0.84 + cloudy + (1.0 - uv.y) * 0.12);
	vec3 city = sky * 0.29 + offices * vec3(0.31, 0.21, 0.11);
	vec2 streak = pane * vec2(117.0, 10.0);
	float seed = hash(vec2(floor(streak.x), 3.0));
	streak.y -= TIME * (1.6 + seed * 2.1) + seed * 31.0;
	float rain = smoothstep(0.40, 0.50, 0.5 - abs(fract(streak.x) - 0.5))
		* smoothstep(0.76, 1.0, fract(streak.y)) * step(0.48, seed);
	vec2 rim = min(uv, 1.0 - uv);
	float glass = smoothstep(0.0, 0.14, min(rim.x, rim.y));
	ALBEDO = mix(sky, city, towers * 0.63) * (0.53 + glass * 0.47 + smoke * 0.08)
		+ rain * vec3(0.056, 0.10, 0.13);
}
