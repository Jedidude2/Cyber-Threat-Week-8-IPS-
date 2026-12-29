shader_type spatial;
render_mode specular_disabled, shadows_disabled, ambient_light_disabled;
// Container Town, far away. Flat colours from the mesh, with pen lines for floors and corrugation.

#include "ink.gdshaderinc"

uniform float glow = 0.0; // for the lamps

varying vec3 spot;
varying vec3 facing;

void vertex() {
	spot = VERTEX;
	facing = NORMAL;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)); // at the very edge of a shape a colour can dip below zero, and that breaks pow
	ALBEDO = paint_out(c);
	// lamps, brighter as it gets dark, and a few lit windows in the ship's white house and along the stacks
	vec3 lamp = c * glow * (1.0 + 1.6 * night.x);
	if (night.x > 0.01 && glow < 0.01) {
		vec3 q = floor(spot * vec3(0.42, 0.36, 0.42));
		float pick = fract(sin(dot(q, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		vec3 f = abs(fract(spot * vec3(0.42, 0.36, 0.42)) - 0.5);
		float pane = step(max(f.x, f.z), 0.30) * step(f.y, 0.22) * step(abs(facing.y), 0.5);
		lamp += vec3(1.0, 0.56, 0.20) * pane * step(0.86, pick) * (0.5 + pick) * night.x;
	}
	EMISSION = paint_out(lamp);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, 1.0, LIGHT_COLOR, ink_light(dot(NORMAL, LIGHT)));
	}
}
