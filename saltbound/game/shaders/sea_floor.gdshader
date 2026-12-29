shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, world_vertex_coords;
// The open sea bed.

#include "ink.gdshaderinc"
#include "caustics.gdshaderinc"
#include "sea_sand.gdshaderinc"

uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;

varying vec3 spot;
varying vec3 lean;
varying float net;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec2 tilt;
	vec3 c = sea_sand(spot.xz, sand, strokes, 1.0, tilt);
	lean = normalize(vec3(-tilt.x, 1.0, -tilt.y));
	net = sea_net(spot, lean);
	ALBEDO = paint_out(c * water_tint(spot.y));
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float d = dot(lean, sea_bend(mat3(INV_VIEW_MATRIX) * LIGHT));
		float lit = 0.72 * smoothstep(-0.02, 0.30, d) + 0.40 * smoothstep(0.55, 0.95, d);
		DIFFUSE_LIGHT += sea_day(lean, spot.y, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION), net);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, ink_light(dot(NORMAL, LIGHT)) * ATTENUATION);
	}
}
