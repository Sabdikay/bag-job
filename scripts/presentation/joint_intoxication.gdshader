shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float phase = 0.0;

void fragment() {
	vec2 p = SCREEN_UV - vec2(0.5);
	float edge = smoothstep(0.06, 0.55, length(p));
	float amount = intensity * edge;
	vec2 drift = vec2(sin(SCREEN_UV.y * 12.0 + phase * 0.9),
		cos(SCREEN_UV.x * 9.0 - phase * 0.7)) * 0.004 * amount;
	vec2 uv = clamp(SCREEN_UV + drift, vec2(0.001), vec2(0.999));
	vec2 fringe = p * 0.004 * amount;
	float softness = 1.1 * amount;
	vec3 image = textureLod(screen_texture, uv, softness).rgb;
	image.r = textureLod(screen_texture, clamp(uv + fringe, vec2(0.001), vec2(0.999)), softness).r;
	image.b = textureLod(screen_texture, clamp(uv - fringe, vec2(0.001), vec2(0.999)), softness).b;
	float grey = dot(image, vec3(0.299, 0.587, 0.114));
	image = mix(vec3(grey), image, 1.0 + 0.20 * intensity);
	image *= mix(vec3(1.0), vec3(1.055, 1.025, 0.98), intensity);
	image = mix(image, image * vec3(0.92, 0.96, 0.93), amount * 0.3);
	COLOR = vec4(image, 1.0);
}
