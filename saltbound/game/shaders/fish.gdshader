shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// Small fish. The body bends as it swims, and the markings are drawn here, so one mesh makes many kinds.
// Per fish: COLOR is the main colour (alpha: how striped), INSTANCE_CUSTOM is the second colour (alpha: its place in the swim).
// In the mesh: u runs from nose to tail. v goes belly 0, back 1, belly 2, and 5 marks a fin.

#include "ink.gdshaderinc"

const vec3 ink_colour = vec3(0.002, 0.003, 0.004);

varying vec4 second;

void vertex() {
	second = INSTANCE_CUSTOM;
	float beat = TIME * 9.0 + INSTANCE_CUSTOM.a * 40.0;
	VERTEX.x += sin(beat - UV.x * 5.0) * 0.085 * UV.x * UV.x + sin(beat) * 0.008;
}

void fragment() {
	float v = 1.0 - UV.y; // models have this turned over when they are brought in
	float up = 1.0 - abs(v - 1.0); // 0 belly, 1 back
	bool fin = v > 3.0;
	vec3 c = COLOR.rgb;
	if (fin) {
		c = mix(second.rgb, ink_colour, 0.35 * step(0.55, fract(UV.x * 26.0)));
	} else {
		float bars = step(0.60, sin(UV.x * 34.0 + sin(up * 5.0) * 0.5) * 0.5 + 0.5) * step(0.20, UV.x) * step(0.22, up);
		c = mix(c, second.rgb, bars * step(0.5, COLOR.a));
		c = mix(c, vec3(0.93, 0.90, 0.80), (1.0 - smoothstep(0.16, 0.24, up)) * 0.75);
		c = mix(c, ink_colour, (1.0 - smoothstep(0.004, 0.012, abs(UV.x - 0.185 - 0.03 * sin(up * 3.1)))) * step(0.2, up) * step(up, 0.8)); // gill
		float eye = distance(vec2(UV.x, up * 0.34), vec2(0.082, 0.66 * 0.34));
		c = mix(c, vec3(0.95), step(eye, 0.028));
		c = mix(c, ink_colour, step(eye, 0.017) + step(abs(eye - 0.030), 0.004));
	}
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
}

void light() {
	float lit = ink_light(abs(dot(NORMAL, LIGHT)));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, -0.4, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
