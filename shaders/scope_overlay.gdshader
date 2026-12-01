// Zoom mode for magnified scopes: drawn over the whole (zoomed-in) view. Black
// outside the scope's field of view, the reticle in the middle.
shader_type canvas_item;
#include "res://shaders/reticle_inc.gdshaderinc"

uniform vec2 size = vec2(1280.0, 720.0);
uniform float radius = 0.3;           // scope picture radius, fraction of half the screen height
uniform float moa_per_px = 1.0;
uniform float fade = 1.0;
uniform int kind = 2;
uniform float dot_moa = 2.0;
uniform vec4 color : source_color = vec4(1.0, 0.2, 0.1, 1.0);

void fragment() {
	vec2 p = UV * size - size * 0.5;
	float r = length(p) / (size.y * 0.5);
	float shadow = smoothstep(radius * 0.93, radius, r);
	vec2 m = vec2(p.x, -p.y) * moa_per_px;
	vec2 g = reticle(kind, m, dot_moa, 0.0, moa_per_px) * (1.0 - shadow);
	vec3 rgb = mix(vec3(0.0), color.rgb * 1.5, g.x);
	float a = max(shadow, max(g.x, g.y));
	COLOR = vec4(rgb, a * fade);
}
