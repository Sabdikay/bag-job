shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 soot = vec3(0.035, 0.027, 0.022);
uniform vec3 lit_dust = vec3(0.20, 0.16, 0.12);
uniform float heat = 0.0;
uniform float smoke_profile : hint_range(0.0, 1.0) = 0.0;
uniform float opacity_scale : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D puff_profile : hint_default_white, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;

varying float age;
varying float seed;

float hash2(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	age = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.x;
	float c = cos(seed);
	float s = sin(seed);
	VERTEX.xy = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy;
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * scale.x,
		INV_VIEW_MATRIX[1] * scale.y, INV_VIEW_MATRIX[2] * scale.z, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 swirl = p * 3.4 + vec2(seed * 1.8, -age * 1.3);
	float curls = noise2(swirl) * 0.56 + noise2(swirl * 2.1) * 0.30 + noise2(swirl * 4.8) * 0.14;
	float volume = 1.0 - smoothstep(0.24, 0.86, length(p) - (curls - 0.43) * 0.5);
	float density = volume * smoothstep(0.17, 0.60, curls);
	float hot = heat * (1.0 - smoothstep(0.20, 0.68, age));
	float flame = pow(density, 0.69) * hot;
	float white_core = smoothstep(0.54, 0.94, flame);
	vec3 smoke = mix(soot, lit_dust, clamp(curls * 0.74 + (1.0 - UV.y) * 0.23, 0.0, 1.0));
	vec3 radiant = mix(vec3(1.0, 0.14, 0.012), vec3(1.0, 0.85, 0.42), white_core);
	ALBEDO = mix(smoke, vec3(0.38, 0.082, 0.016), flame) + radiant * flame * 4.5;
	float depth = texture(scene_depth, SCREEN_UV).r;
	float clip_z = mix(depth * 2.0 - 1.0, depth, CLIP_SPACE_FAR + 1.0);
	vec4 surface = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, clip_z, 1.0);
	float contact_fade = smoothstep(0.0, 0.27, VERTEX.z - surface.z / surface.w);
	float border = 1.0 - smoothstep(0.75, 0.98, max(abs(p.x), abs(p.y)));
	float texture_density = texture(puff_profile, UV).a;
	float opacity = mix(max(density, flame), 1.0, smoke_profile);
	ALPHA = opacity * opacity_scale * COLOR.a * contact_fade * border * texture_density * (1.0 - smoothstep(0.77, 0.99, age));
}
