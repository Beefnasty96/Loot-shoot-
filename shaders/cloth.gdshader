shader_type spatial;
render_mode cull_disabled;  // clothes are open shells: show their inside at the cuffs and collars
// detail: R = shading/seams (x main colour), G = secondary mask (x accent colour)
// Patterns (GearDB.PATTERNS) are drawn in the cloth's rest-pose position, which
// gear_build.py stores in the vertex colour: (x + 1) / 2, y + 0.5, z / 2 (metres).
// So the camo, plaid or stripes stay put on the cloth however the body moves.
//   0 solid   1 woodland camo   2 multi-terrain camo   3 plaid   4 stripes   5 heather

uniform sampler2D detail : filter_linear_mipmap, hint_default_white;
uniform vec3 main_color : source_color = vec3(0.5);
uniform vec3 accent_color : source_color = vec3(0.08);
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform int pattern = 0;
uniform vec3 pat1 : source_color = vec3(0.2);
uniform vec3 pat2 : source_color = vec3(0.3);
uniform vec3 pat3 : source_color = vec3(0.1);

varying vec3 rest;

void vertex() {
	rest = vec3(COLOR.r * 2.0 - 1.0, COLOR.g - 0.5, COLOR.b * 2.0);
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	return 0.6 * noise(p) + 0.3 * noise(p * 2.1 + 7.3) + 0.1 * noise(p * 4.3 + 2.9);
}

// 1 where a band of `width` repeats every `period` along t.
float band(float t, float period, float width) {
	float d = abs(fract(t / period) - 0.5) * period;
	return 1.0 - smoothstep(width * 0.5 - 0.002, width * 0.5 + 0.002, d);
}

vec3 pattern_color(vec3 p) {
	if (pattern == 1) {         // woodland: big irregular blobs, elongated sideways
		vec3 q = p * vec3(7.0, 7.0, 4.5);
		vec3 c = main_color;
		c = mix(c, pat1, step(0.52, fbm(q)));
		c = mix(c, pat2, step(0.56, fbm(q + 31.7)));
		c = mix(c, pat3, step(0.62, fbm(q * 1.4 + 57.1)));
		return c;
	} else if (pattern == 2) {  // multi-terrain: soft large patches with small dark spots
		vec3 q = p * 6.0;
		vec3 c = main_color;
		c = mix(c, pat1, smoothstep(0.5, 0.54, fbm(q)));
		c = mix(c, pat2, smoothstep(0.55, 0.59, fbm(q + 13.1)));
		c = mix(c, pat3, step(0.66, noise(p * 26.0 + 3.0)));
		return c;
	} else if (pattern == 3) {  // plaid: two crossing sets of wide bands, thin lines between
		float u = p.x + p.y * 0.8;
		float v = p.z;
		float a = band(u, 0.09, 0.034);
		float b = band(v, 0.09, 0.034);
		vec3 c = mix(main_color, mix(main_color, pat1, 0.55), max(a, b));
		c = mix(c, pat1, a * b);
		c = mix(c, pat2, max(band(u + 0.045, 0.09, 0.004), band(v + 0.045, 0.09, 0.004)));
		return c;
	} else if (pattern == 4) {  // stripes round the body
		return mix(main_color, pat1, band(p.z, 0.045, 0.018));
	} else if (pattern == 5) {  // heather: flecked knit
		return mix(main_color, pat1, smoothstep(0.55, 0.9, noise(p * 260.0)) * 0.6);
	}
	return main_color;
}

void fragment() {
	vec4 d = texture(detail, UV);
	vec3 c = mix(pattern_color(rest), accent_color, d.g) * d.r;
	ALBEDO = FRONT_FACING ? c : c * 0.45;
	ROUGHNESS = roughness;
}
