shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The glow round each lamp on the cable. It is what you see from the far end of a dark room.

#include "colour.gdshaderinc"

uniform float power = 0.0;
uniform vec3 lamp_colour : source_color = vec3(1.0, 0.72, 0.36);

varying float on;

void vertex() {
	vec3 mid = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 eye = (VIEW_MATRIX * vec4(mid, 1.0)).xyz;
	on = smoothstep(-0.002, 0.004, power - INSTANCE_CUSTOM.x);
	float size = 0.75 + 0.02 * -eye.z;
	POSITION = PROJECTION_MATRIX * vec4(eye + vec3(VERTEX.xy * size * on, 0.10), 1.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float a = pow(max(1.0 - r, 0.0), 2.6) * 0.55 + smoothstep(0.30, 0.0, r) * 0.25;
	ALBEDO = paint_out(paint_in(lamp_colour) * a * on);
}
