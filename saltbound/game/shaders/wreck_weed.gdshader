shader_type spatial;
render_mode ambient_light_disabled, cull_disabled;
// Ribbons of weed. They stream in the water and hang limp out of it.

#include "wreck.gdshaderinc"

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = CUSTOM0.z * CUSTOM0.z;
	float wet = smoothstep(0.1, -0.25, root.y);
	vec3 push = vec3(sin(TIME * 0.9 + root.x * 0.8 + root.y * 1.3), 0.15 * sin(TIME * 1.7 + root.z), cos(TIME * 0.75 + root.z * 0.9 + root.y)) * 0.20 * t * wet;
	push += vec3(0.05, 0.02, -0.06) * sin(TIME * 2.1 - root.y * 2.6 + root.x) * t * wet;
	VERTEX += (transpose(mat3(MODEL_MATRIX)) * push);
	WRECK_VERTEX
}

void fragment() {
	vec3 n = normalize(way) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float rib = abs(fract(UV.y * 9.0) - 0.5);
	c *= mix(0.62, 1.15, ink_steps(clamp(0.35 + 0.5 * age + 0.3 * sin(UV.x * 21.0) * rib, 0.0, 0.99), 3.0));
	c += c * wreck_dance(vec3(0.0, 1.0, 0.0));
	ALBEDO = paint_out(c);
	EMISSION = wreck_lamps(c, n);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += wreck_day(mat3(INV_VIEW_MATRIX) * NORMAL, 0.45 * smoothstep(0.25, 0.6, ATTENUATION));
	} else if (SPECULAR_AMOUNT > 0.01) {
		DIFFUSE_LIGHT += ink_lamp_on(wreck_day(mat3(INV_VIEW_MATRIX) * NORMAL, 0.0), LIGHT_COLOR, 0.6 * ATTENUATION);
	}
}
