shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// The island: sand, soil and grass, wet sand at the waterline, and below that the same sand as the open sea bed.

#include "ink.gdshaderinc"
#include "caustics.gdshaderinc"
#include "sea_sand.gdshaderinc"

uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
uniform vec3 sand_tint : source_color = vec3(1.0);
uniform vec3 soil_tint : source_color = vec3(1.0);
uniform vec3 grass : source_color = vec3(0.34, 0.44, 0.16);
uniform float tile = 3.2;
uniform float soil_amount : hint_range(0.0, 1.0) = 1.0;

varying vec3 spot;
varying vec3 facing;
varying vec3 lean;
varying float net;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec2 p = spot.xz;
	float grow = COLOR.r * soil_amount;
	vec3 s = paint_in(texture(sand, p / tile).rgb);
	// a second, bigger, turned copy hides the repeat
	s = mix(s, paint_in(texture(sand, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (tile * 2.7)).rgb), 0.4) * paint_in(sand_tint);
	vec3 g = paint_in(texture(soil, p / tile).rgb) * paint_in(soil_tint);
	float blot = texture(strokes, p / 23.0).b;
	float grown = grow + (blot - 0.5) * 0.9 + (dot(g, vec3(0.4)) - 0.25) * 0.8;
	float edge = clamp(fwidth(grown), 0.02, 0.3);
	float is_soil = smoothstep(0.45 - edge, 0.45 + edge, grown);
	g = mix(g, g * paint_in(grass) * 4.6, smoothstep(0.55, 0.80, grow + (blot - 0.5) * 0.6));
	vec3 c = mix(s, g, is_soil);
	// a pen line where the sand stops
	c *= 1.0 - 0.55 * (1.0 - smoothstep(0.0, edge * 1.5 + 0.02, abs(grown - 0.45))) * step(0.01, grow);
	c *= COLOR.b;

	float swash = 0.16 + 0.10 * sin(TIME * 0.8 + p.x * 0.25 + p.y * 0.2) + (blot - 0.5) * 0.25;
	c = mix(c, c * vec3(0.58, 0.60, 0.62), (1.0 - smoothstep(swash - 0.05, swash + 0.05, spot.y)));
	lean = normalize(facing);
	net = 0.0;
	if (spot.y < 0.1) {
		vec2 tilt;
		vec3 under = sea_sand(p, sand, strokes, smoothstep(0.88, 0.97, lean.y), tilt);
		float wet = 1.0 - smoothstep(-1.8, -0.3, spot.y);
		c = mix(c, under, wet);
		lean = normalize(lean + vec3(-tilt.x, 0.0, -tilt.y) * wet);
		net = sea_net(spot, lean);
	}
	c *= water_tint(spot.y);
	ALBEDO = paint_out(ink_wet(c, vec3(0.0, smoothstep(-0.2, 0.3, spot.y), 0.0)));
	ROUGHNESS = 1.0;
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float lit = 0.72 * smoothstep(-0.02, 0.16, d) + 0.28 * smoothstep(0.42, 0.62, d);
	if (LIGHT_IS_DIRECTIONAL) {
		float shadow = smoothstep(0.25, 0.6, ATTENUATION);
		if (spot.y < 0.1) {
			float e = dot(lean, sea_bend(mat3(INV_VIEW_MATRIX) * LIGHT));
			lit = mix(0.72 * smoothstep(-0.02, 0.30, e) + 0.40 * smoothstep(0.55, 0.95, e), lit, smoothstep(-1.2, 0.1, spot.y));
			DIFFUSE_LIGHT += sea_day(lean, spot.y, LIGHT_COLOR, lit * shadow, net);
		} else {
			DIFFUSE_LIGHT += ink_day(lean, spot.y, LIGHT_COLOR, lit * shadow);
		}
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
