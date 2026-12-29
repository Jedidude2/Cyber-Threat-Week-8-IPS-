shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// The island: sand, soil and grass, wet sand at the waterline, dancing light on the sea bed.

#include "ink.gdshaderinc"

uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
uniform vec3 sand_tint : source_color = vec3(1.0);
uniform vec3 soil_tint : source_color = vec3(1.0);
uniform vec3 grass : source_color = vec3(0.34, 0.44, 0.16);
uniform float tile = 3.2;
uniform float soil_amount : hint_range(0.0, 1.0) = 1.0;

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	if (spot.y < 0.1) {
		vec2 drift = vec2(TIME * 0.05, TIME * 0.035);
		float web = max(texture(strokes, p / 7.0 + drift).r, texture(strokes, p.yx / 9.0 - drift).r);
		c += c * web * 1.1 * (1.0 - smoothstep(-0.4, 0.05, spot.y)) * smoothstep(-9.0, -2.0, spot.y);
	}
	c *= mix(vec3(1.0), vec3(0.62, 0.92, 0.92), (1.0 - smoothstep(-3.0, 0.0, spot.y)));
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float lit = 0.72 * smoothstep(-0.02, 0.16, d) + 0.28 * smoothstep(0.42, 0.62, d);
	lit *= mix(0.35, 1.0, smoothstep(-5.0, 0.0, spot.y)); // sunlight fades as you go down
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, spot.y, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
