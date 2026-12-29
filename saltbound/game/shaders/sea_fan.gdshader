shader_type spatial;
render_mode specular_disabled, cull_disabled, ambient_light_disabled, world_vertex_coords;
stencil_mode write, 1; // tells the browser version's pen this is a leaf
// Sea fans. The lace is a picture with holes in it.

#include "reef.gdshaderinc"

void fragment() {
	vec4 lace = texture(picture, at);
	ALBEDO = paint_out(COLOR.rgb * COLOR.rgb * paint_in(lace.rgb) * 2.0 * water_tint(spot.y));
	ALPHA = lace.a;
	ALPHA_SCISSOR_THRESHOLD = mix(0.5, 0.16, smoothstep(2.0, 9.0, -VERTEX.z)); // fine threads would vanish further off
	ROUGHNESS = 0.5;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	net = sea_net(spot, vec3(0.0, 0.6, 0.0));
}

void light() {
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 sun = sea_bend(mat3(INV_VIEW_MATRIX) * LIGHT);
		float lit = max(ink_light(abs(dot(n, sun)) + 0.2), see_through);
		DIFFUSE_LIGHT += sea_day(n, spot.y, LIGHT_COLOR, lit * smoothstep(0.2, 0.7, ATTENUATION), net);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, ink_light(abs(dot(NORMAL, LIGHT))) * ATTENUATION);
	}
}
