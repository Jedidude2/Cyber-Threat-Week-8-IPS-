shader_type spatial;
render_mode unshaded, ambient_light_disabled, shadows_disabled;
// The glass of the lamps along the cable. Each one lights when the power gets to it, with a stutter.

#include "colour.gdshaderinc"

uniform float power = 0.0;
uniform vec3 lamp_colour : source_color = vec3(1.0, 0.72, 0.36);

varying float along;

void vertex() {
	along = CUSTOM0.z;
}

void fragment() {
	float past = power - along;
	float on = smoothstep(-0.002, 0.002, past);
	float shake = mix(step(0.4, fract(sin(floor(TIME * 24.0) + along * 91.0) * 43758.5)), 1.0, smoothstep(0.0, 0.03, past)); // it stutters as the power arrives
	float rim = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 dull = mix(vec3(0.05, 0.06, 0.06), vec3(0.20, 0.21, 0.19), smoothstep(0.2, 0.9, rim));
	vec3 hot = mix(lamp_colour * 1.6, vec3(2.6, 2.3, 1.7), smoothstep(0.35, 0.8, rim));
	ALBEDO = paint_out(mix(dull, hot, on * shake));
}
