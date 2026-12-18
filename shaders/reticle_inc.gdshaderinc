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
	} else if (kind == 4) {
		// AUG A1: a thick black ring, 6 mils across inside and 12 outside (inner radius
		// 10.31 MOA, outer 20.63): put the target in the middle.
		float w = max(0.0, px * 0.5);
		black = smoothstep(10.31 - w - px, 10.31 - w, r) * (1.0 - smoothstep(20.63 + w, 20.63 + w + px, r));
	} else if (kind == 3) {
		// Mil-dot (first focal plane, so it's true at every power): a thin black cross,
		// 0.25 mil dots at 1-4 mils each way, and heavy posts from 5 mils out.
		float mil = 3.4377;
		vec2 a = abs(m);
		black = max(ret_line(m, vec2(-5.0 * mil, 0.0), vec2(5.0 * mil, 0.0), 0.07, px),
				ret_line(m, vec2(0.0, -5.0 * mil), vec2(0.0, 5.0 * mil), 0.07, px));
		// Heavy posts: half a mil thick (USMC pattern).
		black = max(black, ret_line(vec2(a.x, m.y), vec2(5.0 * mil, 0.0), vec2(60.0 * mil, 0.0), 0.86, px));
		black = max(black, ret_line(vec2(m.x, a.y), vec2(0.0, 5.0 * mil), vec2(0.0, 60.0 * mil), 0.86, px));
		float rad = max(dot_moa * 0.5, px * 1.1);
		for (int i = 1; i <= 4; i++) {
			float d = min(length(vec2(a.x - float(i) * mil, m.y)), length(vec2(m.x, a.y - float(i) * mil)));
			black = max(black, 1.0 - smoothstep(rad, rad + px, d));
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
