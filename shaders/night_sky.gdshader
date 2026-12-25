shader_type sky;
// Night sky: a dark blue gradient, stars, and the moon where the (moon) light is.
// No TIME, so with the sky set to PROCESS_MODE_QUALITY its radiance is worked out once.

uniform float star_seed = 0.0;
uniform vec3 zenith : source_color = vec3(0.006, 0.009, 0.022);
uniform vec3 horizon : source_color = vec3(0.03, 0.038, 0.065);
uniform vec3 ground : source_color = vec3(0.012, 0.012, 0.016);

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419) + star_seed);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float stars(vec3 dir, float scale, float density) {
	vec3 p = dir * scale;
	vec3 cell = floor(p);
	float h = hash(cell);
	if (h < 1.0 - density) {
		return 0.0;
	}
	vec3 centre = cell + 0.5 + (vec3(hash(cell + 3.1), hash(cell + 7.7), hash(cell + 1.9)) - 0.5) * 0.6;
	centre = normalize(centre) * scale;          // onto the sky, so every star shows
	float d = length(p - centre);
	float bright = (h - (1.0 - density)) / density;
	return smoothstep(0.3, 0.0, d) * (0.35 + 0.65 * bright);
}

void sky() {
	vec3 d = EYEDIR;
	float up = d.y;
	vec3 col = mix(horizon, zenith, smoothstep(0.0, 0.6, up));
	if (up < 0.0) {
		col = mix(horizon, ground, smoothstep(0.0, 0.08, -up));
	}
	if (up > 0.02) {
		float fade = smoothstep(0.02, 0.18, up);
		float s = stars(d, 180.0, 0.012) + stars(d, 420.0, 0.006) * 0.6;
		col += vec3(0.85, 0.9, 1.0) * s * fade * 0.9;
	}
	if (LIGHT0_ENABLED) {
		vec3 m = LIGHT0_DIRECTION;     // toward the moon
		float a = dot(d, m);
		float disc = smoothstep(0.99955, 0.99975, a);
		col = mix(col, vec3(0.82, 0.85, 0.9), disc);
		col += vec3(0.08, 0.1, 0.16) * pow(max(a, 0.0), 300.0);
	}
	COLOR = col;
}
