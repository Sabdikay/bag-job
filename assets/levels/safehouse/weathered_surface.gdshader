shader_type spatial;

uniform vec4 base : source_color = vec4(0.36, 0.28, 0.23, 1.0);
uniform int surface = 0;
uniform float metal = 0.0;
uniform float rough = 0.87;
varying vec3 world_position;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 p = world_position;
	vec3 n = abs(normalize(world_normal));
	vec2 uv = n.y > 0.6 ? p.xz : vec2(n.x > n.z ? p.z : p.x, p.y);
	float clouds = noise(uv * 1.65) * 0.66 + noise(uv * 7.5) * 0.34;
	float grit = noise(uv * 104.0);
	vec3 color = base.rgb * (0.61 + clouds * 0.58 + grit * 0.23);
	float relief = grit * 0.06;
	ROUGHNESS = rough;
	METALLIC = metal;
	if (surface == 1 && n.y < 0.6) {
		vec2 courses = uv / vec2(0.325, 0.108);
		courses.x += mod(floor(courses.y), 2.0) * 0.5;
		vec2 brick = floor(courses);
		vec2 edge = min(fract(courses), 1.0 - fract(courses));
		float border = min(edge.x * 3.0, edge.y);
		float mortar = smoothstep(0.025, 0.072, border);
		float variation = hash(brick);
		vec3 clay = color * mix(0.69, 1.3, variation);
		clay *= mix(vec3(1.05, 0.92, 0.87), vec3(0.77, 0.83, 0.91), hash(brick + 17.0));
		float paint = (1.0 - smoothstep(1.00, 1.07, p.y + 0.1 * clouds))
			* smoothstep(0.19, 0.46, noise(uv * 17.1) * 0.6 + clouds * 0.4);
		clay = mix(clay, vec3(0.12, 0.185, 0.18) * (0.57 + clouds * 0.4), paint * 0.83);
		color = mix(vec3(0.106, 0.100, 0.086) * (0.6 + clouds * 0.38), clay, mortar);
		relief += mortar * 0.22;
	} else if (surface == 2) {
		vec2 shifted = uv + vec2(noise(uv * 2.1), noise(uv * 2.7 + 3.0)) * 0.06;
		vec2 slab = abs(fract(shifted / 3.95 + vec2(0.13, 0.56)) - 0.5);
		float seam = 1.0 - smoothstep(0.0005, 0.005, 0.5 - max(slab.x, slab.y));
		float fractures = 1.0 - smoothstep(0.006, 0.030, abs(noise(shifted * 4.4) - 0.55));
		fractures *= smoothstep(0.57, 0.72, noise(uv * 1.55));
		float car_stain = 1.0 - smoothstep(0.32, 1.38, length((p.xz - vec2(-4.42, 4.40)) * vec2(1.17, 0.47)) + clouds * 0.78);
		float stains = max(car_stain * .82, smoothstep(0.58, 0.83, clouds) * .8);
		color *= 1.0 - max(max(seam * 0.54, fractures * 0.28), stains * 0.67);
		float wet = (1.0 - smoothstep(0.2, 2.2, abs(p.z - 8.08))) * smoothstep(0.33, 0.67, clouds);
		ROUGHNESS = mix(rough, 0.30, wet * 0.74 + car_stain * 0.12);
		relief -= 0.10 * seam + 0.03 * fractures;
	} else if (surface == 3) {
		float flecks = smoothstep(0.61, 0.82, clouds * 0.52 + noise(uv * 29.0) * 0.48);
		color = mix(color, vec3(0.21, 0.064, 0.023) * (0.46 + grit * 0.54), flecks * 0.80);
		ROUGHNESS = mix(rough, 0.92, flecks);
		relief += flecks * 0.03;
	} else if (surface == 4) {
		float grain = noise(uv * vec2(17.0, 112.0));
		float scratches = smoothstep(0.75, 0.91, noise(uv * vec2(2.0, 89.0)));
		color *= 0.61 + grain * 0.61 + scratches * 0.34;
		relief += grain * 0.04;
	}
	ALBEDO = color;
	// Surface-gradient bump follows the texture across every face.
	vec3 t = cross(dFdy(VERTEX), NORMAL);
	vec3 b = cross(NORMAL, dFdx(VERTEX));
	float determinant = dot(dFdx(VERTEX), t);
	vec3 gradient = sign(determinant) * (dFdx(relief) * t + dFdy(relief) * b);
	NORMAL = normalize(abs(determinant) * NORMAL - 0.013 * gradient);
}
