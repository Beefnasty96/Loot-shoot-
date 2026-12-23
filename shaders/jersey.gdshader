shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert;
// Team clothes with a number on the chest and back (GearItem.numbered): the cloth shader's
// detail texture and three colours, without the patterns, plus the numerals in digits.png
// (tools/textures/make_digits.py), laid on by the cloth's rest-pose position.

uniform sampler2D detail : filter_linear_mipmap, hint_default_white;
uniform sampler2D digits : filter_linear_mipmap, hint_default_black;
uniform vec3 main_color : source_color = vec3(0.5);
uniform vec3 accent_color : source_color = vec3(0.9);
uniform vec4 trim_color : source_color = vec4(0.0);
uniform vec3 number_color : source_color = vec3(0.9);
uniform float trim_metal : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform int number = 0;                  // 1 to 99; 0 = none

varying vec3 rest;

void vertex() {
	rest = vec3(COLOR.r * 2.0 - 1.0, COLOR.g - 0.5, COLOR.b * 2.0);
}

// R, G of the numeral at (u across, v down), both 0 to 1 over the whole number.
vec2 numeral(float u, float v) {
	bool two = number > 9;
	float cell = two ? u * 2.0 : u * 2.0 - 0.5;
	if (cell < 0.0 || cell >= (two ? 2.0 : 1.0) || v < 0.0 || v > 1.0) {
		return vec2(0.0);
	}
	int d = (two && cell < 1.0) ? number / 10 : number % 10;
	return texture(digits, vec2((float(d) + clamp(fract(cell), 0.02, 0.98)) / 10.0, v)).rg;
}

void fragment() {
	vec4 d = texture(detail, UV);
	float t = d.b * trim_color.a;
	vec3 c = mix(mix(main_color, accent_color, d.g), trim_color.rgb, t);
	if (number > 0 && abs(rest.x) < 0.13) {
		// The wearer's left is +x: it's on the right from in front, on the left from behind.
		bool front = rest.y < 0.0;
		float h = front ? 0.2 : 0.25;
		float w = h * 0.96;
		float mid = front ? 1.235 : 1.27;
		vec2 n = numeral((front ? rest.x : -rest.x) / w + 0.5, (mid + h * 0.5 - rest.z) / h);
		c = mix(c, main_color * 0.3, smoothstep(0.35, 0.65, n.y));
		c = mix(c, number_color, smoothstep(0.35, 0.65, n.x));
	}
	c *= d.r;
	ALBEDO = FRONT_FACING ? c : c * 0.45;
	ROUGHNESS = mix(roughness, 0.45, t);
	METALLIC = trim_metal * t;
}
