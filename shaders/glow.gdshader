shader_type spatial;
render_mode unshaded, shadows_disabled;
// Bulbs, embers, dials: the vertex colour (sRGB), as bright as `energy`.
uniform float energy = 1.6;

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * energy;
}
