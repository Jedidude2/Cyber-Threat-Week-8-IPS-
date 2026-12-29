shader_type spatial;
render_mode specular_disabled, cull_disabled, ambient_light_disabled, world_vertex_coords;
// Coral, sponges, shells and everything else on the reef that is stiff or nearly so.

#include "reef.gdshaderinc"

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = paint_out(grown_colour(COLOR.rgb));
	ROUGHNESS = 1.0;
	net = sea_net(spot, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void light() {
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = ink_light(dot(n, sea_bend(mat3(INV_VIEW_MATRIX) * LIGHT)));
		lit = max(lit, see_through * smoothstep(0.2, 0.9, dot(-VIEW, LIGHT) * 0.5 + 0.5));
		DIFFUSE_LIGHT += sea_day(n, spot.y, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION), net);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, ink_light(dot(NORMAL, LIGHT)) * ATTENUATION);
	}
}
