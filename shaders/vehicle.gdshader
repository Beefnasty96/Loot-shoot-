shader_type spatial;
render_mode specular_disabled, diffuse_lambert, cull_back;
// Parked cars (scripts/levels/vehicles.gd). One material for a whole car: the vertex colour is
// each part's own, uv.x says where the car's paint goes (the instance's custom colour), and
// uv.y how much sky a part shows at a glancing angle. That stands in for a shine: real
// specular is off in levels (LevelKit.matte). It's part of the surface colour, so a car in
// a dark garage stays dark.

varying flat vec3 coat;

vec3 linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	coat = linear(INSTANCE_CUSTOM.rgb);
}

void fragment() {
	vec3 c = linear(COLOR.rgb);
	c = mix(c, c * coat, UV.x);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float glance = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float sky = smoothstep(-0.05, 0.55, r.y) * (0.12 + 0.88 * glance * glance) * UV.y;
	ALBEDO = mix(c, vec3(0.50, 0.60, 0.70), sky * 0.5);
	ROUGHNESS = 1.0;
}
