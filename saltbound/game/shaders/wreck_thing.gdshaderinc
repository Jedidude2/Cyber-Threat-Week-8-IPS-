// Furniture, cargo and machines aboard the wreck. They wear their own pictures and share the wreck's light, its weed and its dark.

#include "wreck.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float glow = 0.0; // for the radio's dial

void vertex() {
	WRECK_VERTEX
}

void fragment() {
	vec3 n = normalize(way);
	vec3 c = paint_in(texture(picture, UV).rgb) * pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	vec3 own = c;
	c = wreck_overgrown(c, n);
	c = mix(c, own, 0.25);
	c += c * wreck_dance(n) * 1.3;
	float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
	c *= 1.0 - 0.45 * shade * ink_hatch(spot, n, 0.045);
	ALBEDO = paint_out(c);
	EMISSION = wreck_lamps(c, n) + paint_out(own * glow);
	ROUGHNESS = 1.0;
#ifdef INDOORS
	FOG = wreck_murk(length(VERTEX), CAMERA_POSITION_WORLD);
#endif
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += wreck_day(mat3(INV_VIEW_MATRIX) * NORMAL, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else if (SPECULAR_AMOUNT > 0.01) {
		DIFFUSE_LIGHT += ink_lamp_on(wreck_day(mat3(INV_VIEW_MATRIX) * NORMAL, 0.0), LIGHT_COLOR, lit * ATTENUATION);
	}
}
