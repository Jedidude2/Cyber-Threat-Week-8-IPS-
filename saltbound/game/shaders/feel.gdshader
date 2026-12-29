shader_type canvas_item;
// A knock or a buzz for the eye: pen strokes that jump in from the edge of the picture, for people with no motors in their
// hands. scripts/feel.gd turns the dials.

uniform float quick = 0.0; // the small motor: many fine strokes that shiver
uniform float slow = 0.0; // the big one: fewer thick ones that reach further in
uniform float shuffle = 0.0; // a new number a few times a second, so no two drawings are the same

const vec3 ink = vec3(0.04, 0.05, 0.07);
const vec3 paper = vec3(0.97, 0.95, 0.88);

float dice(float n, float seed) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

// A ring of strokes that point at the middle of the picture. x is how much ink is here, y picks its colour.
vec2 strokes(float turned, float out_from_middle, float many, float reach, float thick, float seed) {
	float at = turned * many;
	float which = floor(at);
	float inner = 1.0 - reach * (0.25 + 0.75 * dice(which, seed));
	float wide = thick * (0.4 + 0.6 * dice(which, seed + 3.0)) * smoothstep(inner, 1.05, out_from_middle);
	float off = abs(fract(at) - 0.5);
	float there = step(0.35, dice(which, seed + 7.0));
	return vec2((1.0 - smoothstep(wide * 0.75, wide, off)) * step(0.004, wide) * there, dice(which, seed + 11.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float wide = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.000001);
	float turned = atan(p.y, p.x * max(wide, 0.01)) / TAU + 0.5;
	float edge = max(abs(p.x), abs(p.y));
	vec2 fine = strokes(turned, edge, 170.0, 0.05 + 0.16 * quick, 0.42, shuffle * 0.31 + 1.0);
	vec2 thick = strokes(turned, edge, 74.0, 0.06 + 0.34 * slow, 0.46, floor(shuffle * 0.5) * 0.17 + 5.0);
	fine.x *= smoothstep(0.05, 0.30, quick);
	thick.x *= smoothstep(0.08, 0.40, slow);
	vec3 c = mix(mix(ink, paper, step(0.55, fine.y)), mix(ink, paper, step(0.70, thick.y)), step(fine.x, thick.x));
	COLOR = vec4(c, max(fine.x, thick.x) * 0.80);
}
