shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_back;
// A cloud of dust, in two flat tones with a soft edge. No ink goes round it, because it isn't solid.

#include "ink.gdshaderinc"

void fragment() {
	float edge = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float lit = smoothstep(-0.05, 0.15, dot(n, sun_direction) + n.y * 0.35);
	vec3 day = ink_day(n, 1.0, vec3(1.0), lit * 0.75);
	ALBEDO = paint_out(paint_in(COLOR.rgb) * day);
	ALPHA = COLOR.a * smoothstep(0.12, 0.62, edge) * 0.8;
}
