shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, shadows_disabled;
// Round puffs from a chimney. Every ball in the mesh is one puff: vertex red is when it sets out, green what kind of puff it is.
// The mesh is made in workshop/build/traders.gd.

#include "ink.gdshaderinc"

uniform vec3 tone : source_color = vec3(0.86, 0.85, 0.82);
uniform float rate = 0.26; // how many times a second a puff sets out
uniform float rise = 2.6; // metres it climbs
uniform float size = 0.40;
uniform float going : hint_range(0.0, 1.0) = 1.0; // 0 when the fire is out
uniform vec3 way = vec3(0.0); // how fast the boat moves, so that it leaves its smoke behind

void vertex() {
	float age = fract(TIME * rate + COLOR.r);
	float big = size * (0.7 + 0.6 * COLOR.g) * smoothstep(-0.10, 0.50, age) * (1.0 - smoothstep(0.55, 1.0, age)) * going;
	vec3 air = (vec3(wind.x, 0.0, wind.y) * 0.45 - way) / rate * 0.55 * age * age;
	vec3 centre = transpose(mat3(MODEL_MATRIX)) * air;
	centre.y += rise * age;
	centre.xz += 0.10 * vec2(sin(age * 9.0 + COLOR.g * 40.0), cos(age * 7.0 + COLOR.g * 60.0));
	VERTEX = centre + VERTEX * max(big, 0.0001);
}

void fragment() {
	ALBEDO = paint_out(paint_in(tone));
	ROUGHNESS = 1.0;
}

void light() {
	float lit = max(ink_light(dot(NORMAL, LIGHT)), 0.25);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, 4.0, LIGHT_COLOR, lit);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
