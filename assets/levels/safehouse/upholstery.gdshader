shader_type spatial;

uniform sampler2D palette : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.45, 0.29, 0.21, 1.0);
uniform vec4 accent : source_color = vec4(0.23, 0.19, 0.18, 1.0);
uniform float rough = 0.73;
uniform bool carpet = false;
varying vec3 object_position;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(21.13, 73.71))) * 43753.35);
}

void vertex() {
	object_position = VERTEX;
}

void fragment() {
	vec3 sample_color = texture(palette, UV).rgb;
	vec3 local = object_position;
	float fleck = hash(floor((local.xz + local.y * 0.71) * 175.0));
	float age = sin(local.x * 9.2 + sin(local.z * 12.2 + local.y * 7.0)) * 0.083
		+ sin(local.z * 25.0 + local.x * 23.0) * 0.024;
	vec3 material_color = mix(tint.rgb, sample_color * 0.6, step(sample_color.b, sample_color.r) * 0.64);
	if (carpet) {
		vec2 border = abs(local.xz);
		float inset = 0.60 * smoothstep(0.66, 0.69, border.y) + 0.44 * smoothstep(1.19, 1.23, border.x);
		float stripe = 0.54 + 0.46 * cos(local.x * 25.0);
		material_color = mix(tint.rgb, accent.rgb, clamp(inset + stripe * 0.20, 0.0, 1.0));
		age += fleck * 0.19;
	}
	ALBEDO = material_color * (0.68 + sample_color.b * 0.6 + age + fleck * 0.11);
	ROUGHNESS = clamp(rough + age * 0.68 + fleck * 0.09, 0.0, 1.0);
}
