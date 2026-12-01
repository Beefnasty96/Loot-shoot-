// A magnified scope's eyepiece in picture-in-picture mode: shows the scope camera's
// view (rendered at the scope's true field of view), the reticle, and the dark ring
// you get when your eye isn't centred behind the eyepiece.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/reticle_inc.gdshaderinc"

uniform sampler2D view : source_color, filter_linear;
uniform vec3 center = vec3(0.0, 0.04, 0.0825);   // eyepiece centre, model space
uniform float radius = 0.012;                     // eyepiece glass radius, m
uniform float fov_moa = 420.0;                    // true field of view across the eyepiece
uniform int kind = 2;
uniform float dot_moa = 2.0;
uniform vec4 color : source_color = vec4(1.0, 0.2, 0.1, 1.0);
uniform float view_px = 384.0;                    // scope view resolution

varying vec3 pos_m;
varying vec3 cam_m;

void vertex() {
	pos_m = VERTEX;
	cam_m = (inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[3].xyz, 1.0)).xyz;
}

void fragment() {
	vec2 uv = (pos_m.xy - center.xy) / radius;              // -1..1 across the glass
	vec3 c = texture(view, vec2(uv.x, -uv.y) * 0.5 + 0.5).rgb;
	vec2 m = uv * fov_moa * 0.5;
	vec2 g = reticle(kind, m, dot_moa, 0.0, fov_moa / view_px);
	c = mix(c, vec3(0.0), g.y);
	c = mix(c, color.rgb * 1.5, g.x);
	// Eye off the axis: the dark ring closes in from the side you've moved to.
	vec2 eye = (cam_m.xy - center.xy) / radius;
	float edge = length(uv + eye * 1.6);
	c *= 1.0 - smoothstep(0.78, 1.0, edge);
	ALBEDO = c;
}
