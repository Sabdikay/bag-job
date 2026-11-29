shader_type spatial;

uniform sampler2D cloth_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloth_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloth_roughness : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 stripe_color : source_color;
uniform float stripe_roughness = 0.7;
uniform float cloth_normal_strength = 0.45;
uniform float cloth_specular = 0.5;
uniform float z_clip_scale = 1.0;

varying vec3 jacket_rest;

void vertex() {
	jacket_rest = CUSTOM0.xyz;
	Z_CLIP_SCALE = z_clip_scale;
}

void fragment() {
	// The jacket was built in a T-pose. Project the two stripes along the
	// top of each sleeve in rest space so they follow the same skin as the cloth.
	float sleeve_distance = abs(jacket_rest.x);
	float stripe_distance = abs(jacket_rest.z + 0.004);
	float edge = clamp(0.6 * fwidth(stripe_distance), 0.0007, 0.0018);
	float band = smoothstep(0.014 - edge, 0.014 + edge, stripe_distance)
		* (1.0 - smoothstep(0.023 - edge, 0.023 + edge, stripe_distance));
	float span = smoothstep(0.168, 0.177, sleeve_distance)
		* (1.0 - smoothstep(0.522, 0.531, sleeve_distance));
	float sleeve_center = mix(1.024, 1.016, smoothstep(0.27, 0.52, sleeve_distance));
	float outer_sleeve = smoothstep(0.034, 0.045, jacket_rest.y - sleeve_center);
	float stripe = band * span * outer_sleeve;
	ALBEDO = mix(texture(cloth_albedo, UV).rgb, stripe_color.rgb, stripe);
	ROUGHNESS = mix(texture(cloth_roughness, UV).g, stripe_roughness, stripe);
	NORMAL_MAP = texture(cloth_normal, UV).rgb;
	NORMAL_MAP_DEPTH = mix(cloth_normal_strength, 0.20, stripe);
	SPECULAR = cloth_specular;
}
