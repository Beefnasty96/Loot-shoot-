shader_type spatial;
render_mode specular_disabled, diffuse_lambert, shadows_disabled;
// A house's mirror: not a real reflection (there are a dozen, in rooms made up on the spot),
// but the plain room one would show, found by following the reflected ray to a ceiling, a
// floor and walls at typical distances. Lit like anything else, so it goes dark with the room.
uniform float room = 2.8;          // how far off the walls are taken to be, m

float inside(vec2 p, vec2 lo, vec2 hi, float soft) {
	vec2 a = smoothstep(lo - soft, lo + soft, p) * (1.0 - smoothstep(hi - soft, hi + soft, p));
	return a.x * a.y;
}

void fragment() {
	vec3 d = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), n));
	float ahead = max(dot(d, n), 0.02);
	float across = dot(d, side);
	float t_far = room / ahead;
	float t_side = room * 0.8 / max(abs(across), 0.001);
	float far = step(t_far, t_side);
	vec2 p = vec2(across, d.y) * min(t_far, t_side);       // where it lands: along the far wall, and up from here
	vec3 c = vec3(0.74, 0.71, 0.65) * mix(0.82, 1.0, far);
	c *= mix(0.86, 1.0, smoothstep(0.0, 0.5, abs(t_far - t_side)));
	// On the far wall: a door, a picture.
	c = mix(c, vec3(0.90, 0.88, 0.83), far * inside(p, vec2(-1.65, -1.6), vec2(-0.72, 0.68), 0.01));
	c = mix(c, vec3(0.70, 0.68, 0.63), far * inside(p, vec2(-1.57, -1.6), vec2(-0.80, 0.60), 0.01));
	c = mix(c, vec3(0.32, 0.23, 0.15), far * inside(p, vec2(0.40, -0.22), vec2(1.12, 0.36), 0.008));
	c = mix(c, vec3(0.55, 0.62, 0.60), far * inside(p, vec2(0.46, -0.16), vec2(1.06, 0.30), 0.008));
	c = mix(c, vec3(0.90, 0.89, 0.85), smoothstep(0.96, 1.00, p.y));
	c = mix(c, vec3(0.90, 0.88, 0.83), smoothstep(-1.26, -1.28, p.y));   // skirting board
	c = mix(c, vec3(0.46, 0.41, 0.34), smoothstep(-1.36, -1.39, p.y));
	ALBEDO = c * COLOR.rgb * vec3(0.93, 0.98, 1.0);
	ROUGHNESS = 1.0;
}
