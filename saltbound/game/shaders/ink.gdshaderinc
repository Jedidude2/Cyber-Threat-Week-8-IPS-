// Pieces of the comic look that every surface shares: light that falls in steps, and pen hatching in the shade.

#include "colour.gdshaderinc"

global uniform vec3 sun_direction; // points from the ground towards the sun

// A tone cut into steps, with edges just soft enough not to flicker.
float ink_steps(float x, float n) {
	float y = x * n;
	float w = clamp(fwidth(y), 0.02, 0.5);
	return (floor(y) + smoothstep(0.5 - w, 0.5 + w, fract(y))) / n;
}

// Pen strokes that run diagonally over a surface. p is a position on the surface in metres.
float ink_hatch(vec3 p, vec3 n, float gap) {
	vec3 a = abs(n);
	vec2 q = a.y > a.x && a.y > a.z ? p.xz : (a.x > a.z ? p.zy : p.xy);
	float wobble = sin(q.x * 9.0 + q.y * 4.0) * 0.12 + sin(q.y * 23.0) * 0.05;
	float l = (q.x + q.y) / gap + wobble;
	float w = fwidth(l);
	float line = (1.0 - smoothstep(0.30 - w, 0.30 + w, abs(fract(l) - 0.5) * 2.0));
	float breaks = smoothstep(-0.55, -0.2, sin((q.x - q.y) * 5.0 + floor(l) * 2.4));
	return line * breaks * (1.0 - smoothstep(0.25, 0.6, w));
}

// Soft light from the whole sky, or from the water around you below the surface. n is the way the surface faces, y its height.
vec3 ink_air(vec3 n, float y) {
	vec3 air = mix(vec3(0.155, 0.270, 0.320), vec3(0.285, 0.350, 0.380), n.y * 0.5 + 0.5);
	return mix(air, vec3(0.090, 0.430, 0.456), (1.0 - smoothstep(-0.8, -0.05, y)) * 0.8);
}

// Everything the sky and the sun do to a surface, together. "sun" is how much sun reaches it, 0 to 1 and a bit over.
// scripts/world.gd evens out the strength of the sun for the browser version.
vec3 ink_day(vec3 n, float y, vec3 light_colour, float sun) {
	return paint_out(ink_air(n, y) + paint_in(light_colour / PI) * sun);
}

// Light from a lamp, added on top.
vec3 ink_lamp(vec3 light_colour, float amount) {
#ifdef SCREEN_COLOURS
	return light_colour / PI * amount * 0.55;
#else
	return light_colour / PI * amount;
#endif
}

// Three tones: shade, half light, full light.
float ink_light(float facing) {
	return 0.60 * smoothstep(-0.01, 0.07, facing) + 0.40 * smoothstep(0.50, 0.60, facing);
}
