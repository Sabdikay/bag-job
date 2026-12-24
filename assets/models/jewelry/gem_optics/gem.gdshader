shader_type spatial;
// Real gemstone: the view ray is traced inside the cut (its facet planes), with total internal
// reflection, colour absorption and dispersion ("fire"). No textures, no transparency sorting.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 planes[112];
uniform int plane_count = 0;
uniform sampler2D studio : filter_linear, repeat_enable;
uniform vec3 absorb = vec3(0.0);      // per unit of girdle radius
uniform float ior = 2.42;
uniform float fire = 0.045;
uniform float brightness = 1.0;
uniform int bounces : hint_range(1, 7) = 5;

varying vec3 op;
varying flat vec3 oc;
varying flat mat3 to_world;

void vertex() {
	op = VERTEX;
	oc = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	to_world = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
}

vec3 env(vec3 d) {
	d = to_world * d;
	vec2 uv = vec2(atan(d.x, -d.z) / TAU, acos(clamp(d.y, -1.0, 1.0)) / PI);
	return min(textureLod(studio, uv, 0.0).rgb, vec3(14.0));
}

float fresnel(float c, float n) {
	float f0 = (n - 1.0) / (n + 1.0);
	f0 *= f0;
	return f0 + (1.0 - f0) * pow(1.0 - clamp(c, 0.0, 1.0), 5.0);
}

void fragment() {
	vec3 d = normalize(op - oc);
	// facet under the pixel
	vec3 n = vec3(0.0, 1.0, 0.0);
	float best = -1e9;
	for (int i = 0; i < plane_count; i++) {
		float s = dot(planes[i].xyz, op) - planes[i].w;
		if (s > best) { best = s; n = planes[i].xyz; }
	}
	float ci = max(-dot(d, n), 0.02);
	float f = fresnel(ci, ior);
	vec3 col = f * env(reflect(d, n));
	vec3 thr = vec3(1.0 - f);
	vec3 p = op - n * 0.0005;
	d = refract(d, n, 1.0 / ior);
	for (int b = 0; b < bounces; b++) {
		float t = 1e9;
		for (int i = 0; i < plane_count; i++) {
			float dn = dot(planes[i].xyz, d);
			if (dn > 1e-4) {
				float q = (planes[i].w - dot(planes[i].xyz, p)) / dn;
				if (q < t) { t = q; n = planes[i].xyz; }
			}
		}
		t = max(t, 0.0);
		p += d * t;
		thr *= exp(-absorb * t);
		float c = dot(d, n);
		float s2 = 1.0 - c * c;
		vec3 nn = vec3(ior - fire, ior, ior + fire);
		vec3 k = 1.0 - nn * nn * s2;
		if (k.x > 0.0) {
			vec3 o = vec3(0.0);
			float fr = 1.0;
			for (int j = 0; j < 3; j++) {
				if (k[j] > 0.0) {
					float ct = sqrt(k[j]);
					float ff = fresnel(ct, ior);
					if (j == 1) fr = ff;
					o[j] = (1.0 - ff) * env(normalize(nn[j] * d + (ct - nn[j] * c) * n))[j];
				}
			}
			col += thr * o;
			thr *= fr;
			if (max(thr.r, max(thr.g, thr.b)) < 0.03) break;
		}
		d = reflect(d, n);
		p -= n * 0.0005;
	}
	col += thr * env(d) * 0.35;
	ALBEDO = col * brightness;
}
