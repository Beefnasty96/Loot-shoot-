// Aiming through a peep (the MP5's rotary drum): the drum is an inch or two from your
// eye, so it's a big dark shape round a small hole, and the front sight's ring sits in
// that hole. Crisp edges (just anti-aliased). Shapes are in units of the hole's radius,
// measured off a photo through a real MP5 drum: a rounded hump above the hole (the
// drum and its ears), wider shoulders below it (the receiver), dark to the bottom.
shader_type canvas_item;

uniform vec2 size = vec2(1280.0, 720.0);
uniform vec2 center = vec2(640.0, 360.0);   // the hole, in pixels (the rear sight on screen)
uniform float ra = 25.0;                     // hole radius, pixels
uniform float fade = 1.0;
uniform vec4 tint : source_color = vec4(0.055, 0.05, 0.048, 1.0);

float sd_round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 u = (UV * size - center) / ra;               // +y is down the screen
	float hump = sd_round_box(u - vec2(0.0, 48.2), vec2(4.3, 50.0), 2.3);     // top 1.8 above the hole
	float shoulders = sd_round_box(u - vec2(0.0, 50.7), vec2(6.8, 50.0), 2.2); // top 0.7 below its centre
	// Blend the two into one outline: a smooth inside curve where the hump meets the
	// shoulders, as on the real drum's ears.
	float k = 0.9;
	float h = clamp(0.5 + 0.5 * (shoulders - hump) / k, 0.0, 1.0);
	float d = mix(shoulders, hump, h) - k * h * (1.0 - h);
	float aa = 1.2 / ra;                             // about a pixel, in hole radii
	float blob = 1.0 - smoothstep(-aa, aa, d);
	float r = length(u);
	float hole = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
	// Light catches the drum's top edge and the rim of the hole a little.
	float rim = (1.0 - smoothstep(0.0, 0.18, -d)) * 0.05 + (1.0 - smoothstep(1.0, 1.25, r)) * 0.04;
	vec3 rgb = tint.rgb + vec3(rim);
	COLOR = vec4(rgb, blob * (1.0 - hole) * fade);
}
