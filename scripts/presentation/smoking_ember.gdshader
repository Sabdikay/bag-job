shader_type spatial;
render_mode cull_disabled;

uniform float draw_heat : hint_range(0.0, 1.0) = 0.25;

float grain(vec2 p) {
 return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
 // Uneven ash edges break up the silhouette of the circular cylinder cap.
 float fleck = grain(floor(UV * 18.0));
 VERTEX.xz *= 0.95 + fleck * 0.10;
}

void fragment() {
 float coarse = grain(floor(UV * vec2(29.0, 13.0)));
 float fine = grain(floor(UV * 93.0));
 float crack = smoothstep(0.72, 0.97, coarse) * (0.6 + fine * 0.4);
 float flicker = 0.9 + 0.1 * sin(TIME * 13.0 + coarse * 18.0);
 ALBEDO = mix(vec3(0.055, 0.040, 0.030), vec3(0.43, 0.40, 0.36), fine * 0.75);
 ROUGHNESS = 0.98;
 EMISSION = vec3(1.0, 0.15, 0.018) * crack * draw_heat * 2.8 * flicker;
}
