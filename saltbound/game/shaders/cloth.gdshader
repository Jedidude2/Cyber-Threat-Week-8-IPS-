shader_type spatial;
render_mode specular_disabled, cull_disabled, ambient_light_disabled;
// A flag. Vertex red is how loose the cloth is: 0 at the pole, 1 at the free edge.

#include "ink.gdshaderinc"
#include "wind.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(0.72, 0.20, 0.13, 1.0);
uniform float flutter = 0.11;
uniform bool flies = false; // swings round its pole, which is at x = 0, to lie along the wind

void vertex() {
	float t = TIME * 5.2;
	float a = COLOR.r;
	float bend = sin(VERTEX.x * 7.5 - t) + 0.45 * sin(VERTEX.x * 13.0 - t * 1.7 + VERTEX.y * 5.0);
	VERTEX.z += bend * flutter * a;
	VERTEX.y += 0.03 * sin(VERTEX.x * 6.0 - t * 0.8) * a;
	NORMAL = normalize(vec3(-cos(VERTEX.x * 7.5 - t) * 7.5 * flutter * a, 0.0, 1.0));
	if (flies) {
		vec2 blow = (vec4(wind.x, 0.0, wind.y, 0.0) * MODEL_MATRIX).xz; // the wind as the ship feels it
		vec2 way = normalize(blow + vec2(0.0001, 0.0));
		float limp = 1.0 - smoothstep(1.5, 4.5, length(wind.xy)); // hangs down when there is hardly any
		VERTEX.y -= VERTEX.x * limp * 0.75;
		VERTEX.x *= 1.0 - 0.55 * limp;
		VERTEX.xz = vec2(way.x * VERTEX.x - way.y * VERTEX.z, way.y * VERTEX.x + way.x * VERTEX.z);
		NORMAL.xz = vec2(way.x * NORMAL.x - way.y * NORMAL.z, way.y * NORMAL.x + way.x * NORMAL.z);
	}
}

void fragment() {
	ALBEDO = paint_out(paint_in(texture(picture, UV).rgb) * paint_in(tint.rgb) * 1.5);
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	float lit = max(ink_light(dot(NORMAL, LIGHT)), 0.35);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, 1.0, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
