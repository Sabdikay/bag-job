shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

instance uniform bool fabric_impact = false;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, 2.15);
	float angle = atan(p.y, p.x);
	float radius = length(p);
	float edge = 0.82 + sin(angle * 5.0 + 0.5) * 0.06 + sin(angle * 9.0) * 0.04;
	float core = 1.0 - smoothstep(0.22, 0.35, radius);
	float rim_radius = radius + sin(angle * 5.0 + 0.8) * 0.065;
	float rim = smoothstep(0.19, 0.35, rim_radius) * (1.0 - smoothstep(0.4, 0.67, rim_radius));
	vec3 stain = mix(vec3(0.17, 0.032, 0.026), vec3(0.29, 0.085, 0.062), rim);
	if (fabric_impact) stain = mix(vec3(0.085), vec3(0.34, 0.31, 0.26), rim);
	ALBEDO = mix(stain, vec3(0.021, 0.012, 0.012), core);
	ALPHA = (1.0 - smoothstep(edge - 0.22, edge, radius)) * mix(0.67, 0.96, max(core, rim));
}
