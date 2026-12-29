shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// What is left of the name on the bow.

#include "wreck.gdshaderinc"

uniform sampler2D letters : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void vertex() {
	WRECK_VERTEX
}

void fragment() {
	if (texture(letters, UV).a < 0.5) {
		discard;
	}
	vec3 c = wreck_overgrown(pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)), normalize(way));
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += wreck_day(mat3(INV_VIEW_MATRIX) * NORMAL, ink_light(dot(NORMAL, LIGHT)) * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, ink_light(dot(NORMAL, LIGHT)) * ATTENUATION);
	}
}
