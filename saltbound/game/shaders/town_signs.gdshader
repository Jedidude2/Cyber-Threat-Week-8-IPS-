shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Signs, windows, posters and the names on containers. What isn't painted is cut out, and windows light up after dark.

#include "town_light.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void vertex() {
	TOWN_VERTEX
}

void fragment() {
	vec4 t = texture(picture, UV);
	vec3 c = paint_in(t.rgb) * COLOR.rgb;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ALBEDO = paint_out(ink_wet(c, n));
	float lamps = town_lamps(given.r);
	EMISSION = paint_out(c * vec3(1.0, 0.72, 0.42) * given.b * (0.05 + 2.6 * lamps));
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += town_day(mat3(INV_VIEW_MATRIX) * NORMAL, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else if (SPECULAR_AMOUNT > 0.01) {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
