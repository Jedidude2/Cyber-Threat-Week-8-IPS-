shader_type spatial;
render_mode specular_disabled, cull_disabled, ambient_light_disabled;
// A patched sail, washing on a line and little flags. The mesh is made in tools/make_boats.py.
// Vertex red is how loose the cloth is there, green tells one piece from the next, and blue is 1 for what hangs from its top edge.

#include "ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float loose = 1.0; // a sail that draws is nearly still. One that has been let go shakes

void vertex() {
	float t = TIME;
	float blow = clamp(length(wind.xy) / 5.5, 0.25, 2.2);
	float free = COLOR.r;
	float wave;
	if (COLOR.b > 0.5) {
		float own = floor(COLOR.g * 0.99 + VERTEX.x * 1.7 + VERTEX.z * 1.3);
		wave = (0.10 * sin(t * 1.7 + own * 2.1) + 0.05 * sin(t * 4.3 + VERTEX.x * 5.0 + VERTEX.z * 5.0 + free * 3.0)) * blow;
	} else {
		wave = 0.10 * sin(t * 0.8) + (0.05 * sin(t * 7.0 - free * 6.0 + COLOR.g * 9.0) + 0.03 * sin(t * 12.0 - free * 9.0)) * blow * loose;
	}
	VERTEX += NORMAL * wave * free;
}

void fragment() {
	vec4 c = texture(picture, UV);
	ALBEDO = paint_out(paint_in(c.rgb));
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	// Thin cloth lets some light through from behind.
	float facing = dot(NORMAL, LIGHT);
	float lit = max(ink_light(facing), 0.55 * step(facing, 0.0));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, 1.0, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
