// Reticles drawn in angle space: m is the offset from the aim point in MOA
// (x right, y up), px is how many MOA one screen pixel covers there. Every line
// is at least about a pixel wide so a 2 MOA dot never vanishes on a small screen.
// Returns (glow, black): illuminated parts and the black etched parts.

float ret_line(vec2 m, vec2 a, vec2 b, float w, float px) {
	vec2 ab = b - a;
	float t = clamp(dot(m - a, ab) / dot(ab, ab), 0.0, 1.0);
	float d = length(m - (a + ab * t));
	w = max(w, px * 0.7);
	return 1.0 - smoothstep(w, w + px, d);
}

vec2 reticle(int kind, vec2 m, float dot_moa, float ring_moa, float px) {
	float r = length(m);
	float glow = 0.0;
	float black = 0.0;
	if (kind == 0 || kind == 1) {
		// Red dot; the holographic sight adds a ring round it.
		float rad = max(dot_moa * 0.5, px * 1.3);
		glow = 1.0 - smoothstep(rad, rad + px, r);
		if (kind == 1) {
			float w = max(1.0, px * 0.7);
			glow = max(glow, 1.0 - smoothstep(w, w + px, abs(r - ring_moa)));
		}
	} else {
		// Prism chevron: tip on the aim point, arms down and out, a black post below
		// with holdover bars for 300 / 400 / 500 / 600 m.
		vec2 q = vec2(abs(m.x), m.y);
		glow = ret_line(q, vec2(0.0), vec2(6.0, -9.0), 0.9, px);
		black = ret_line(m, vec2(0.0, -11.0), vec2(0.0, -40.0), 0.5, px);
		float ys[4] = float[](-14.0, -20.0, -27.0, -35.0);
		float ws[4] = float[](8.0, 6.5, 5.0, 3.5);
		for (int i = 0; i < 4; i++) {
			black = max(black, ret_line(m, vec2(-ws[i], ys[i]), vec2(ws[i], ys[i]), 0.5, px));
		}
	}
	return vec2(glow, black);
}
