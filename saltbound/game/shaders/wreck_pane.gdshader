shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Portholes seen from outside: dark, with a slant of sky across them.

#include "wreck.gdshaderinc"

void vertex() {
	WRECK_VERTEX
}

void fragment() {
	vec3 n = normalize(way);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - spot);
	vec3 r = reflect(-eye, n);
	float slant = fract((spot.x + spot.z) * 0.9 + spot.y * 1.4 + r.x * 0.8 + r.y);
	float w = clamp(fwidth(slant), 0.01, 0.3);
	float band = smoothstep(0.55 - w, 0.55 + w, slant) * (1.0 - smoothstep(0.80 - w, 0.80 + w, slant)) + smoothstep(0.88 - w, 0.88 + w, slant) * (1.0 - smoothstep(0.94, 0.94 + w, slant));
	vec3 c = mix(vec3(0.010, 0.020, 0.024), vec3(0.16, 0.24, 0.26), band * 0.7);
	ALBEDO = paint_out(wreck_overgrown(c, n));
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += wreck_day(mat3(INV_VIEW_MATRIX) * NORMAL, 0.3);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, ink_light(dot(NORMAL, LIGHT)) * ATTENUATION);
	}
}
