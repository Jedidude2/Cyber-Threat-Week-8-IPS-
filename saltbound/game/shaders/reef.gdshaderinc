// Everything that grows on the bottom: coral, sponge, weed. One mesh holds the colour, one shared picture holds the pen strokes.
// The whole part of u says how much a point gives to the swell, 0 to 15. The whole part of v says how much it keeps its own
// colour, 0 to 3, when a copy is tinted. The tint is the custom colour of a MultiMesh copy, with alpha 1. See tools/reef_kit.py.
// Colours in the mesh, and the tint, are kept as they look on a screen and squared here.

#include "ink.gdshaderinc"
#include "waves.gdshaderinc"
#include "caustics.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float sway = 1.0; // 1 moves as far as the water does
uniform float flutter = 0.05; // quick small movements, in metres
uniform float see_through : hint_range(0.0, 1.0) = 0.0; // how much light comes through thin things
uniform float pale : hint_range(0.0, 1.0) = 0.0; // how much of the pen is left out
uniform float bright = 2.3;

varying vec3 spot;
varying vec2 at;
varying float net;

// How far the water has been carried to and fro at this place, in metres. The same swell as on the surface, weaker further down.
vec3 sea_drift(vec3 p) {
	vec3 move = vec3(0.0);
	float calm = sea_calm(p.xz);
	for (int i = 0; i < 3; i++) {
		vec4 w = sea_waves_a[i];
		float k = max(length(w.xy), 0.0001);
		move.xz -= w.xy / k * w.z * calm * exp(k * min(p.y, 0.0) * 0.7) * sin(dot(w.xy, p.xz) + w.w);
	}
	move.xz += 0.09 * vec2(sin(TIME * 0.7 + p.x * 0.31 + p.z * 0.12), cos(TIME * 0.53 + p.z * 0.37)); // there is always a little
	return move;
}

void vertex() { // in the world, see world_vertex_coords
	float loose = floor(UV.x) / 15.0;
	COLOR.rgb *= mix(vec3(1.0), INSTANCE_CUSTOM.rgb, INSTANCE_CUSTOM.a * (1.0 - floor(UV.y) / 3.0));
	at = fract(UV);
	spot = VERTEX;
	if (loose > 0.0) {
		vec3 push = sea_drift(spot) * sway;
		vec3 quick = vec3(sin(TIME * 1.9 + spot.x * 5.0 + spot.y * 3.0), 0.5 * sin(TIME * 1.4 + spot.z * 6.0), cos(TIME * 1.6 + spot.z * 5.0 - spot.y * 2.0)) * flutter;
		push = push * loose * loose + quick * loose;
		push.y -= dot(push.xz, push.xz) * 0.30; // bends down as it leans
		VERTEX += push;
	}
#ifdef FROM_THE_DEEP
	// Tall weed that stands in deep water is folded away for somebody above it. Its thin tops would look like bright wire.
	float deep = 1.0 - smoothstep(-6.0, -4.5, MODEL_MATRIX[3].y);
	VERTEX = mix(VERTEX, MODEL_MATRIX[3].xyz, deep * smoothstep(0.35, 0.8, CAMERA_POSITION_WORLD.y));
#endif
}

vec3 grown_colour(vec3 painted) {
	vec3 p = mix(paint_in(texture(picture, at).rgb), vec3(0.80), pale);
	vec3 c = painted * painted * p * bright;
	return c / (1.0 + 0.32 * max(c.r, max(c.g, c.b))) * water_tint(spot.y); // bright, and still short of white
}
