shader_type spatial;
render_mode unshaded;

uniform vec4 phosphor : source_color = vec4(0.31, 0.66, 0.60, 1.0);
uniform bool television = false;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	vec2 edge = abs(uv - 0.5);
	float vignette = 1.0 - smoothstep(0.29, 0.52, max(edge.x, edge.y));
	float scanlines = 0.89 + 0.11 * cos(uv.y * 390.0);
	float sweep = 1.0 - smoothstep(0.02, 0.16, abs(fract(uv.y - TIME * 0.19) - 0.5));
	float static_noise = hash(floor(uv * vec2(180.0, 110.0)) + floor(TIME * 13.0));
	float image = television ? 0.30 + 0.44 * static_noise : 0.13 + 0.06 * static_noise;
	ALBEDO = phosphor.rgb * vignette * (image * scanlines + sweep * 0.14);
}
