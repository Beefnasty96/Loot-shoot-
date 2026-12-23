shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled, diffuse_lambert;  // no half-vector: see LevelKit.matte (the light inside a shade, in line with your eye, drew a black square)
// A cloth or glass lampshade with a bulb in it: brightest around its middle.
uniform sampler2D weave : source_color, filter_linear_mipmap, repeat_enable;
uniform float energy = 0.85;

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * mix(vec3(1.0), texture(weave, UV * 4.0).rgb, 0.5);
	ALBEDO = c * 0.5;
	ROUGHNESS = 0.9;
	EMISSION = c * energy * mix(0.62, 1.05, abs(NORMAL.z));
}
