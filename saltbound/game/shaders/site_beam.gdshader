shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The beam that sweeps round from the drowned light. UV.y runs from the lamp out to the end, UV.x across it.

#include "ink.gdshaderinc"

uniform float power = 1.0;
uniform vec3 lamp_colour : source_color = vec3(1.0, 0.88, 0.62);

void fragment() {
	float side = abs(dot(normalize(NORMAL), VIEW));
	float a = pow(max(1.0 - UV.y, 0.0), 1.7) * smoothstep(0.0, 0.03, UV.y) * smoothstep(0.02, 0.75, side);
	a *= 0.06 + 0.22 * clamp(night.x, 0.0, 1.0) + 0.14 * foul.x;
	ALBEDO = paint_out(paint_in(lamp_colour) * a * power * smoothstep(0.5, 6.0, -VERTEX.z));
}
