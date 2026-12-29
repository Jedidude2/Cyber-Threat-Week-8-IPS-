shader_type spatial;
render_mode specular_disabled, shadows_disabled, ambient_light_disabled;
// Container Town, far away. Flat colours from the mesh, with pen lines for floors and corrugation.

#include "ink.gdshaderinc"

uniform float glow = 0.0; // for the lamps

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)); // at the very edge of a shape a colour can dip below zero, and that breaks pow
	ALBEDO = paint_out(c);
	EMISSION = paint_out(c * glow);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, 1.0, LIGHT_COLOR, ink_light(dot(NORMAL, LIGHT)));
	}
}
