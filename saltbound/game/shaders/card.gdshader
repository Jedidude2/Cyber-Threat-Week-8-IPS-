shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// A small painted card, or a board with a picture on it. The picture is an icon with clear edges.

#include "ink.gdshaderinc"

uniform sampler2D icon : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 paper : source_color = vec3(0.90, 0.82, 0.64);
uniform float known : hint_range(0.0, 1.0) = 1.0; // 0 shows only a grey shape
uniform vec2 at = vec2(0.5, 0.40); // the middle of the picture, across and down
uniform float big = 0.86; // its height, as a part of the height of the card
uniform float shape = 1.12; // how much wider the card is than it is high

varying float high;

void vertex() {
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec2 p = (UV - at) * vec2(shape, 1.0) / big + 0.5;
	vec4 pic = p.x > 0.0 && p.y > 0.0 && p.x < 1.0 && p.y < 1.0 ? texture(icon, p) : vec4(0.0);
	vec3 c = paint_in(paper) * (0.94 + 0.06 * sin(UV.y * 47.0 + sin(UV.x * 21.0) * 1.7));
	c = mix(c, mix(c * 0.26, paint_in(pic.rgb), known), pic.a * mix(0.62, 1.0, known));
	vec2 edge = min(UV, 1.0 - UV) * vec2(shape, 1.0);
	float line = 1.0 - smoothstep(0.018, 0.028, abs(min(edge.x, edge.y) - 0.045));
	c = mix(c, vec3(0.10, 0.05, 0.03), line * 0.75);
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT) * 0.5 + 0.5);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, high, LIGHT_COLOR, lit * mix(0.5, 1.0, smoothstep(0.25, 0.6, ATTENUATION)));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
