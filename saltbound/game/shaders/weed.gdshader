shader_type spatial;
render_mode specular_disabled, cull_disabled, ambient_light_disabled, world_vertex_coords;
stencil_mode write, 1; // tells the browser version's pen this is a leaf
// Kelp, sea grass and brown weed. Light shines through the leaves, and the pen goes easy on them.

#define FROM_THE_DEEP
#include "reef.gdshaderinc"

void fragment() {
	ALBEDO = paint_out(grown_colour(COLOR.rgb));
	ROUGHNESS = 0.5; // tells the full version's pen this is a leaf
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	net = sea_net(spot, vec3(0.0, 0.6, 0.0));
}

void light() {
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 sun = sea_bend(mat3(INV_VIEW_MATRIX) * LIGHT);
		float behind = see_through * smoothstep(-0.2, 0.8, dot(mat3(INV_VIEW_MATRIX) * -VIEW, sun));
		float lit = max(ink_light(abs(dot(n, sun)) * 0.7 + 0.15), behind * 1.5);
		DIFFUSE_LIGHT += sea_day(n, spot.y, LIGHT_COLOR, lit * smoothstep(0.2, 0.7, ATTENUATION), net);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, ink_light(abs(dot(NORMAL, LIGHT))) * ATTENUATION);
	}
}
