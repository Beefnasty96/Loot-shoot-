shader_type spatial;
render_mode unshaded, shadows_disabled;
// A mirror in a room that doesn't change: looks its reflection up in one wide picture taken
// from the mirror (tools/textures/bake_mirror.gd), corrected for the room's walls. The mirror
// faces world -Z.
uniform sampler2D view : source_color, filter_linear, repeat_disable;
uniform vec3 from_point;      // where the picture was taken
uniform vec3 room_min;
uniform vec3 room_max;
uniform float half_fov_tan = 1.6;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
	vec3 far_wall = mix(room_min, room_max, step(vec3(0.0), d));
	vec3 t = (far_wall - world_pos) / (d + vec3(0.00001));
	vec3 hit = world_pos + d * min(t.x, min(t.y, t.z)) - from_point;
	float depth = max(-hit.z, 0.05);
	vec2 uv = vec2(hit.x, -hit.y) / depth / half_fov_tan * 0.5 + 0.5;
	ALBEDO = texture(view, uv).rgb * vec3(0.86, 0.90, 0.92);
}
