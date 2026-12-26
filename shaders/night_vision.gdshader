shader_type canvas_item;
// Night vision through a tube (scripts/combat/night_vision.gd): the screen in one colour
// (green or white phosphor), brightened with a soft curve, bright lights flaring into
// halos, grain and the odd sparkle, and the tube's round edge. Gen 1 is a monocular
// (the other eye sees the dark world beside it), Gen 2 one round view, Gen 3 two
// overlapping circles.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec3 tint = vec3(0.35, 1.0, 0.42);
uniform float gain = 2.0;          // brightness curve
uniform float noise_amt = 0.1;     // grain
uniform float soft = 1.0;          // blur, in mip levels (resolution of the tube)
uniform float halo = 0.5;          // flare round bright lights
uniform int mask_mode = 0;         // 0 monocular, 1 one circle, 2 two circles
uniform float radius = 0.42;       // in screen heights
uniform float spread = 0.17;       // dual tubes: each circle's centre off the middle
uniform float aspect = 1.7778;
uniform float outside = 0.12;      // monocular: how much of the unaided world shows round it
uniform float fade = 1.0;          // turning on / off

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 raw = textureLod(screen_tex, uv, soft).rgb;
	float l = dot(raw, vec3(0.299, 0.587, 0.114));
	// Lights bloom into halos (Gen 1 worst).
	float wide = dot(textureLod(screen_tex, uv, 4.5).rgb, vec3(0.333));
	float mid = dot(textureLod(screen_tex, uv, 3.0).rgb, vec3(0.333));
	l += (max(wide - 0.7, 0.0) * 1.5 + max(mid - 0.85, 0.0)) * halo;
	l = 1.0 - exp(-l * gain);
	l = smoothstep(0.03, 0.95, l);      // deep blacks, a bright top that still has detail
	// Grain that moves every frame, and now and then a bright speck.
	vec2 px = floor(uv * vec2(aspect * 540.0, 540.0));
	float t = floor(TIME * 30.0);
	l += (hash(px + t * 1.37) - 0.5) * noise_amt;
	l += step(0.9993, hash(px * 0.71 + t * 3.1)) * noise_amt * 4.0;
	// The tube: round edge, darker towards it.
	vec2 p = (uv - 0.5) * vec2(aspect, 1.0);
	float d = length(p);
	if (mask_mode == 2) {
		d = min(length(p - vec2(spread, 0.0)), length(p + vec2(spread, 0.0)));
	}
	float inside = smoothstep(radius, radius - 0.025, d);
	float vig = 1.0 - smoothstep(radius * 0.55, radius, d) * 0.4;
	vec3 tube = tint * clamp(l, 0.0, 1.2) * vig;
	vec3 beside = mask_mode == 0 ? raw * outside : vec3(0.0);
	vec3 col = mix(beside, tube, inside);
	COLOR = vec4(mix(raw, col, fade), 1.0);
}
