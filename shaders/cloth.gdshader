shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert;  // (no half-vector: LevelKit.matte) clothes are open shells: show their inside at the cuffs and collars
// detail: R = shading/seams (x main colour), G = secondary mask (x accent colour),
//   B = trim mask (x trim colour: brass, steel...), only on items with a trim colour
// Patterns (GearDB.PATTERNS) are drawn in the cloth's rest-pose position, which
// gear_build.py stores in the vertex colour: (x + 1) / 2, y + 0.5, z / 2 (metres).
// So the camo, plaid or stripes stay put on the cloth however the body moves.
//   0 solid   1 woodland camo   2 multi-terrain camo   3 plaid   4 stripes   5 heather
//   6 pinstripe (down the body, along the sleeves)   7 serape (bands down from the shoulders)
//   8 printed silk (mirrored scrolls)

uniform sampler2D detail : filter_linear_mipmap, hint_default_white;
uniform vec3 main_color : source_color = vec3(0.5);
uniform vec3 accent_color : source_color = vec3(0.08);
uniform vec4 trim_color : source_color = vec4(0.0);  // a = 0: no trim
uniform float trim_metal : hint_range(0.0, 1.0) = 0.0;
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
	} else if (pattern == 6) {  // pinstripe: thin chalk lines; far off they blend into the cloth
		// Which way this bit of cloth faces (at rest), from how the rest position changes across the
		// screen: stripes run down it, whichever way that is, and follow the slant of the legs.
		vec3 rn = abs(cross(dFdx(p), dFdy(p)));
		float leg = 0.095 + max(0.0, 0.93 - p.z) * 0.128 - max(0.0, 0.5 - p.z) * 0.044;
		float t = abs(p.x) > 0.2 && p.z > 1.2 ? (rn.z > rn.y ? p.y : p.z) : (rn.x > rn.y ? p.y : abs(p.x) - leg);
		float period = 0.024;
		float px = max(fwidth(t), 0.0001);
		float w = max(0.0028, px);
		float d = abs(fract(t / period) - 0.5) * period;
		float line = (1.0 - smoothstep(w * 0.5, w * 0.5 + px, d)) * (0.0028 / w);
		return mix(main_color, pat1, line * 0.75);
	} else if (pattern == 7) {  // serape: bands of all three colours, down from the neck and out along the arms
		float t = max(abs(p.x) - 0.2, 0.0) + (1.52 - p.z);
		float k = fract(t / 0.21);
		vec3 c = main_color;
		c = mix(c, pat1, step(0.1, k) * step(k, 0.3));
		c = mix(c, pat2, step(0.16, k) * step(k, 0.24));
		c = mix(c, pat3, step(0.42, k) * step(k, 0.47) + step(0.55, k) * step(k, 0.6));
		c = mix(c, pat2, step(0.7, k) * step(k, 0.9));
		c = mix(c, pat1, step(0.76, k) * step(k, 0.84));
		return c;
	} else if (pattern == 8) {  // printed silk: gilt scrolls, mirrored down the middle
		vec2 q = vec2(abs(p.x) * 1.15, p.z + abs(p.y) * 0.25) * 25.0;
		for (int i = 0; i < 3; i++) {
			q += 0.62 * sin(q.yx * 1.35 + vec2(1.3, 2.1) * float(i + 1));
		}
		float s = sin(q.x) * cos(q.y);
		float px = max(fwidth(s), 0.02);
		vec3 c = mix(main_color, pat2, smoothstep(0.62 - px, 0.62 + px, abs(s)));
		c = mix(c, pat1, 1.0 - smoothstep(0.1, 0.1 + px, abs(abs(s) - 0.42)));
		return mix(c, pat1, smoothstep(0.86 - px, 0.86 + px, abs(s)));
	}
	return main_color;
}

void fragment() {
	vec4 d = texture(detail, UV);
	float t = d.b * trim_color.a;
	vec3 c = mix(mix(pattern_color(rest), accent_color, d.g), trim_color.rgb, t) * d.r;
	ALBEDO = FRONT_FACING ? c : c * 0.45;
	ROUGHNESS = mix(roughness, 0.45, t);
	METALLIC = trim_metal * t;
}
