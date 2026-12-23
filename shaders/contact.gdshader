shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
// Soft dark patches where things meet the floor (CabinKit). The vertex colour is how dark.
uniform float strength = 0.9;

void fragment() {
	ALBEDO = vec3(0.012, 0.008, 0.005);
	ALPHA = clamp(COLOR.r * strength, 0.0, 0.92);
}
