shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, world_vertex_coords;
// Rock on the sea bed, grown over with pink and brown, with bright crusts here and there and sand in its hollows.
// Vertex colour: red is how much grows here, green is sand, blue is shade (0 is dark). UV: which colours grow here, 0 to 1 twice.

#include "ink.gdshaderinc"
#include "caustics.gdshaderinc"
#include "sea_sand.gdshaderinc"

uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
uniform float tile = 2.6; // metres
uniform vec3 stone : source_color = vec3(0.70, 0.62, 0.52);
uniform vec3 blush : source_color = vec3(0.78, 0.50, 0.60);
uniform vec3 turf : source_color = vec3(0.62, 0.58, 0.32);
uniform vec3 plum : source_color = vec3(0.56, 0.42, 0.56);

varying vec3 spot;
varying vec3 facing;
varying vec3 lean;
varying float net;

void vertex() {
	spot = VERTEX;
	facing = NORMAL;
}

float grain(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Soft lumps, 0 to 1. They run right round a shape, so there are no seams.
float lumps(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(grain(i), grain(i + vec3(1, 0, 0)), grain(i + vec3(0, 1, 0)), grain(i + vec3(1, 1, 0)));
	vec4 b = vec4(grain(i + vec3(0, 0, 1)), grain(i + vec3(1, 0, 1)), grain(i + vec3(0, 1, 1)), grain(i + vec3(1, 1, 1)));
	a = mix(a, b, f.z);
	a.xy = mix(a.xz, a.yw, f.x);
	return mix(a.x, a.y, f.y);
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 a = abs(n);
	float big = lumps(spot * 1.15);
	float small = lumps(spot * 4.3 + 17.0);
	// the picture, from whichever side the rock faces most
	vec3 dx = dFdx(spot) / tile, dy = dFdy(spot) / tile, p = spot / tile;
	float wob = (small - 0.5) * 0.22;
	vec3 r;
	if (a.y + wob > max(a.x, a.z) * 0.95) {
		r = textureGrad(rock, p.xz, dx.xz, dy.xz).rgb;
	} else if (a.x + wob > a.z) {
		r = textureGrad(rock, p.zy + vec2(0.37, 0.61), dx.zy, dy.zy).rgb;
	} else {
		r = textureGrad(rock, p.xy, dx.xy, dy.xy).rgb;
	}
	float tone = dot(paint_in(r), vec3(0.35, 0.45, 0.20));
	float rough = mix(0.36, tone, 0.75);

	// what covers it: tan stone, pink crust in the shade and on the walls, brown green turf where the light falls
	float where = UV.x + (big - 0.5) * 0.55 + (small - 0.5) * 0.22;
	float e = clamp(fwidth(where) * 1.2, 0.03, 0.3);
	vec3 c = mix(paint_in(stone), paint_in(turf), smoothstep(0.30, 0.75, n.y + (big - 0.5) * 0.7) * 0.75);
	c = mix(c, paint_in(blush), smoothstep(0.50 - e, 0.50 + e, where) * 0.85);
	c = mix(c, paint_in(plum), smoothstep(0.66 - e, 0.66 + e, where + (1.0 - COLOR.b) * 0.15) * 0.85);
	c *= 0.42 + 1.75 * rough;

	// bright crusts: sponge and small coral, each patch in one colour with a drawn edge
	float grow = lumps(spot * 2.3 + 41.0) + (small - 0.5) * 0.34 + (COLOR.r - 0.5) * 0.60 + (tone - 0.35) * 0.30;
	float w = clamp(fwidth(grow), 0.010, 0.2);
	float crust = smoothstep(0.86 - w, 0.86 + w, grow);
	float kind = UV.y * 4.0 + (lumps(spot * 0.8 + 90.0) - 0.5) * 2.4;
	vec3 bright = vec3(0.93, 0.50, 0.24);
	bright = kind > 1.0 ? vec3(0.86, 0.36, 0.48) : bright;
	bright = kind > 2.0 ? vec3(0.93, 0.74, 0.34) : bright;
	bright = kind > 3.0 ? vec3(0.62, 0.46, 0.84) : bright;
	float dots = smoothstep(0.35, 0.8, length(fract(p.xz * 26.0 + p.y * vec2(19.0, 23.0)) - 0.5) * 2.0); // the little mouths of the coral
	c = mix(c, bright * bright * (0.55 + 1.05 * rough) * mix(1.0, 0.72 + 0.40 * dots, 1.0 - smoothstep(0.02, 0.05, length(dx) + length(dy))), crust);
	c *= 1.0 - 0.60 * (1.0 - smoothstep(0.0, w * 1.4 + 0.018, abs(grow - 0.86))) * (1.0 - smoothstep(0.12, 0.2, w));

	vec2 tilt;
	float level = smoothstep(0.80, 0.95, n.y);
	vec3 s = sea_sand(spot.xz, sand, strokes, level, tilt);
	float sandy = COLOR.g + (small - 0.5) * 0.35 + (big - 0.5) * 0.25 - (tone - 0.35) * 0.4;
	float f = clamp(fwidth(sandy), 0.012, 0.25);
	float is_sand = smoothstep(0.5 - f, 0.5 + f, sandy);
	c = mix(c, s, is_sand);
	c *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, f * 1.5 + 0.02, abs(sandy - 0.5)));
	c *= mix(0.02, 1.0, smoothstep(0.0, 0.9, COLOR.b));
	lean = normalize(n + vec3(-tilt.x, 0.0, -tilt.y) * is_sand + (vec3(small, big, tone) - 0.5) * vec3(0.7, 0.2, -0.7) * (1.0 - is_sand));
	net = sea_net(spot, lean) * COLOR.b;
	ALBEDO = paint_out(c * water_tint(spot.y));
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float d = dot(lean, sea_bend(mat3(INV_VIEW_MATRIX) * LIGHT));
		float lit = 0.62 * smoothstep(-0.02, 0.16, d) + 0.42 * smoothstep(0.46, 0.66, d);
		DIFFUSE_LIGHT += sea_day(lean, spot.y, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION), net);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, ink_light(dot(NORMAL, LIGHT)) * ATTENUATION);
	}
}
