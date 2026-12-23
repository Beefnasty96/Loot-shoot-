shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Flames on a flat card (Hearth crosses a few): rising noise cut to a flame's outline.
uniform float seed = 0.0;
uniform float energy = 1.5;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float y = 1.0 - UV.y;
	float t = TIME * 1.35 + seed * 7.0;
	float n = noise(vec2(UV.x * 5.0 + seed, y * 3.2 - t * 1.6)) * 0.62 + noise(vec2(UV.x * 11.0 - seed, y * 7.0 - t * 2.7)) * 0.38;
	float x = (UV.x - 0.5) * 2.0 + (n - 0.5) * 0.55 * y;
	// Three tongues of different heights.
	float shape = 0.0;
	shape = max(shape, 1.0 - abs(x) * 1.55 - y * 1.05);
	shape = max(shape, 1.0 - abs(x + 0.42) * 2.6 - y * 1.55);
	shape = max(shape, 1.0 - abs(x - 0.44) * 2.5 - y * 1.40);
	float f = smoothstep(0.05, 0.75, shape * 1.25 + (n - 0.52) * 1.15);
	f *= smoothstep(0.0, 0.06, y);
	vec3 col = mix(vec3(0.55, 0.06, 0.01), vec3(1.0, 0.36, 0.05), smoothstep(0.0, 0.5, f));
	col = mix(col, vec3(1.0, 0.82, 0.38), smoothstep(0.55, 1.0, f));
	ALBEDO = col * f * energy;
	ALPHA = f;
}
