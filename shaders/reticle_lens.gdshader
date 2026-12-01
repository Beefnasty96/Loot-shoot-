// The glass of a red dot / holographic sight. The reticle is collimated: it sits
// on the optic's axis at infinity, so it's drawn from the angle between your line of
// sight and the axis (model -Z), not from where on the glass you look. Move your eye
// and the dot stays on the target; the glass edge cuts it off if you go too far.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
#include "res://shaders/reticle_inc.gdshaderinc"

uniform int kind = 0;                 // 0 dot, 1 holographic
uniform vec4 color : source_color = vec4(1.0, 0.12, 0.08, 1.0);
uniform float dot_moa = 2.0;
uniform float ring_moa = 34.0;        // ring radius
uniform float brightness = 1.0;       // 0 = reticle off
uniform vec4 glass : source_color = vec4(0.35, 0.45, 0.5, 0.08);
uniform float px_moa = 7.0;           // MOA one screen pixel covers (set every frame)

varying vec3 pos_m;
varying vec3 cam_m;

void vertex() {
	pos_m = VERTEX;
	cam_m = (inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[3].xyz, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(pos_m - cam_m);
	float fwd = -d.z;
	vec2 g = vec2(0.0);
	if (fwd > 0.2) {
		vec2 m = atan(d.xy / fwd) * 3437.75;
		g = reticle(kind, m, dot_moa, ring_moa, px_moa) * brightness;
	}
	ALBEDO = mix(glass.rgb, color.rgb * 1.6, g.x);
	ALPHA = mix(glass.a, 1.0, g.x);
}
