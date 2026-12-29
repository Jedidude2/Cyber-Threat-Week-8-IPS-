shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Flames cut out of paper: a dark edge, red, orange, yellow and a pale heart. Every card turns to face whoever looks.
// The mesh is made in workshop/build/bench.gd. All four corners of a card sit at its foot, UV says which corner it is,
// and the colour holds a number of its own, how wide it is and how tall, in metres.

#include "ink.gdshaderinc"

uniform float strength : hint_range(0.0, 1.5) = 1.0;
uniform vec3 lean = vec3(0.0); // how far the tips are blown, in metres
uniform float heart = 1.0; // 0 for a low red fire

varying float own;
varying vec2 at;

float hash(vec2 p) {
	p = fract(p * vec2(0.3183, 0.3679) + 0.1);
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x * 43.7);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	own = COLOR.r * 10.0;
	at = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float big = length(MODEL_MATRIX[1].xyz);
	vec3 foot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to_eye = INV_VIEW_MATRIX[3].xyz - foot;
	vec3 side = normalize(vec3(to_eye.z, 0.0, -to_eye.x) + vec3(0.00001));
	// seen from above, a card that stands up straight has no height, so it tips back a little
	float above = clamp(normalize(to_eye).y, 0.0, 1.0);
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) - normalize(vec3(to_eye.x, 0.0, to_eye.z) + vec3(0.00001)) * above * 0.75);
	float tall = COLOR.b * strength * (0.86 + 0.14 * sin(TIME * 7.0 + own * 5.0));
	vec3 p = foot + side * at.x * 0.5 * COLOR.g * mix(0.55, 1.0, min(strength, 1.0)) * big + up * at.y * tall * big + lean * at.y * at.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	float t = floor((TIME + own) * 15.0) / 15.0; // fifteen pictures a second, as if somebody drew them
	float n = noise(vec2(at.x * 1.5 + own * 9.0, at.y * 1.9 - t * 2.3));
	float m = noise(vec2(at.x * 3.2 - own * 5.0, at.y * 3.8 - t * 3.9));
	float x = abs(at.x + (n - 0.5) * 1.0 * at.y);
	float wide = 0.74 * pow(max(1.0 - at.y, 0.0), 0.72) * smoothstep(-0.16, 0.20, at.y);
	float f = wide - x + (m - 0.5) * 0.42 * at.y;
	if (f < 0.0) {
		discard;
	}
	float e = f - at.y * 0.16;
	vec3 c = vec3(0.10, 0.014, 0.004);
	c = mix(c, vec3(0.80, 0.075, 0.008), step(0.045, f));
	c = mix(c, vec3(1.0, 0.24, 0.018), step(0.13, e));
	c = mix(c, vec3(1.0, 0.56, 0.070), step(0.26, e));
	c = mix(c, vec3(1.0, 0.86, 0.42), step(0.43, e) * step(0.3, heart));
	ALBEDO = paint_out(c);
}
