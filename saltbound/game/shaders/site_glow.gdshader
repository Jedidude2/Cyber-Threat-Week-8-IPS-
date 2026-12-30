shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The glow round a lamp out at sea. It gets bigger with the distance, so you can steer by it from far off in the dark.

#include "ink.gdshaderinc"

uniform float power = 1.0;
uniform vec3 lamp_colour : source_color = vec3(1.0, 0.80, 0.45);
uniform float size = 0.9;
uniform float grows = 0.022;

void vertex() {
	vec3 eye = (VIEW_MATRIX * vec4((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(eye + vec3(VERTEX.xy * (size + grows * -eye.z), 0.25), 1.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float a = pow(max(1.0 - r, 0.0), 2.8) * 0.50 + smoothstep(0.20, 0.0, r) * 0.55;
	ALBEDO = paint_out(paint_in(lamp_colour) * a * power);
}
