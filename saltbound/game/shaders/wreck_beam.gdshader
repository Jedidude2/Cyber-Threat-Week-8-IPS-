shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// Light that falls through holes in the deck into dark water. COLOR.r says how strong, COLOR.g is 1 for the hatch that opens later.

#include "ink.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
uniform float opened = 0.0;

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float side = abs(dot(normalize(NORMAL), VIEW)); // soft where you look along it
	float streaks = texture(strokes, vec2(UV.x * 0.35 + TIME * 0.010, TIME * 0.014)).b;
	float a = COLOR.r * mix(1.0, opened, COLOR.g) * smoothstep(0.0, 0.7, side) * pow(max(1.0 - UV.y, 0.0), 1.4) * smoothstep(0.0, 0.05, UV.y);
	a *= mix(0.45, 1.25, smoothstep(0.38, 0.62, streaks)) * smoothstep(0.3, 2.5, -VERTEX.z);
	vec3 c = (light_under * vec3(0.9, 1.0, 0.85) + light_sun * 0.10) * a * 0.30;
	ALBEDO = paint_out(c);
}
