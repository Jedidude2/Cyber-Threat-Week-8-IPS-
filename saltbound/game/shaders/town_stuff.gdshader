shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Everything in Container Town that isn't steel: boards, awnings, crates, fish, pots and plants. The ink is in the picture.

#include "town_light.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float thin = 0.0; // how much sun comes through it from the other side, for awnings

void vertex() {
	TOWN_VERTEX
}

void fragment() {
	vec3 c = paint_in(texture(picture, UV).rgb) * COLOR.rgb;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
	c *= 1.0 - 0.31 * shade * ink_hatch(spot, facing, 0.035);
	ALBEDO = paint_out(ink_wet(c, n));
	EMISSION = paint_out(c * given.b * (0.15 + 2.2 * town_lamps(given.r)));
	ROUGHNESS = 1.0;
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	if (LIGHT_IS_DIRECTIONAL) {
		float through = thin * smoothstep(0.0, 0.5, dot(-NORMAL, LIGHT));
		DIFFUSE_LIGHT += town_day(mat3(INV_VIEW_MATRIX) * NORMAL, max(lit * smoothstep(0.25, 0.6, ATTENUATION), through));
	} else if (SPECULAR_AMOUNT > 0.01) {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
