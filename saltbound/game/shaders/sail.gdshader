shader_type spatial;
render_mode specular_disabled, cull_disabled, ambient_light_disabled;
// The cloth of a sail. Vertex red runs from the mast (0) to the free edge (1), green from the boom (0) to the yard (1).
// scripts/sail.gd says how far up it is, how the wind fills it and how much it flaps.

#include "ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float up : hint_range(0.0, 1.0) = 1.0;
uniform float fill : hint_range(-1.2, 1.2) = 0.6; // how far it bulges, and to which side
uniform float flap : hint_range(0.0, 1.5) = 0.0;

varying float high;

vec3 bent(vec3 p, float u, float v) {
	float t = TIME;
	float free = smoothstep(0.0, 0.25, u);
	float belly = sin(3.14159 * pow(max(u, 0.0), 0.72)) * (0.35 + 0.65 * sin(3.14159 * (0.12 + 0.80 * v)));
	float z = fill * 0.46 * belly * mix(0.4, 1.0, up);
	float ripple = sin(u * 7.0 - t * 11.0 + v * 2.6) + 0.55 * sin(u * 13.0 - t * 17.0 - v * 4.0) + 0.3 * sin(v * 9.0 + t * 7.0);
	z += ripple * free * (0.012 + flap * 0.12 * u);
	z += (1.0 - up) * 0.09 * sin(v * 21.0 + u * 3.0) * sin(3.14159 * v); // it hangs in folds while it goes up
	return vec3(p.x - abs(fill) * 0.05 * u - flap * 0.05 * u * (0.5 + 0.5 * sin(t * 9.0 + v * 3.0)), p.y * mix(0.08, 1.0, up), z);
}

void vertex() {
	float u = COLOR.r;
	float v = COLOR.g;
	vec3 p = VERTEX;
	vec3 here = bent(p, u, v);
	vec3 a = bent(p + vec3(0.06, 0.0, 0.0), u + 0.034, v) - here;
	vec3 b = bent(p + vec3(0.0, 0.06, 0.0), u, v + 0.032) - here;
	VERTEX = here;
	NORMAL = normalize(cross(a, b));
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	ALBEDO = paint_out(paint_in(texture(picture, UV).rgb));
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	float front = ink_light(dot(NORMAL, LIGHT));
	float back = ink_light(dot(-NORMAL, LIGHT)) * 0.55; // the sun shines through old canvas
	float lit = max(max(front, back), 0.12);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, high, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
