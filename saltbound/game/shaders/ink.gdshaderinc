// Pieces of the comic look that every surface shares: light that falls in steps, and pen hatching in the shade.

#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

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

// Water takes the red out of light first and then the green, so things further down are bluer and darker.
vec3 ink_deep(float y) {
	return exp2(min(y + 1.5, 0.0) * vec3(0.12, 0.045, 0.015));
}

// Soft light from the whole sky, or from the water around you below the surface. n is the way the surface faces, y its height.
vec3 ink_air(vec3 n, float y) {
	vec3 air = mix(light_below, light_above, n.y * 0.5 + 0.5);
	return mix(air, light_under * ink_deep(y), (1.0 - smoothstep(-0.8, -0.05, y)) * 0.8);
}

// Adds the sun to the light of the sky. The strength of both comes from scripts/weather.gd and not from the light in the
// scene, so there may only ever be one DirectionalLight3D.
vec3 ink_sum(vec3 air, vec3 sun) {
	vec3 day = air + light_sun * sun;
#ifdef SCREEN_COLOURS
	day = mix(day, paint_out(air + paint_in(light_sun) * 0.6976 * sun), flat_light);
#endif
	return day;
}

// Everything the sky and the sun do to a surface, together. "sun" is how much sun reaches it, 0 to 1 and a bit over.
vec3 ink_day(vec3 n, float y, vec3 _light_colour, float sun) {
	return ink_sum(ink_air(n, y), vec3(sun));
}

// Light from a lamp, added on top. The browser version adds lamps and daylight up as screen colours, where the same lamp
// counts for far too much. So work out how much brighter it makes the light that is there already, and add only that.
// "day" is that light. Give it for places that are darker than the open sea, such as a room in the wreck.
vec3 ink_lamp_on(vec3 day, vec3 light_colour, float amount) {
	vec3 lamp = light_colour / PI * amount;
#ifdef SCREEN_COLOURS
	lamp = mix(paint_in(paint_out(day + lamp) - paint_out(day)), lamp * 0.55, flat_light);
#endif
	return lamp;
}

vec3 ink_lamp(vec3 light_colour, float amount) {
	return ink_lamp_on(light_above * 0.75 + light_sun * 0.3, light_colour, amount);
}

// Rain darkens whatever it has soaked, most of all what lies open to the sky. n is the way it faces, in the world.
vec3 ink_wet(vec3 c, vec3 n) {
	return c * (1.0 - night.z * (0.20 + 0.18 * smoothstep(0.1, 0.8, n.y)));
}

// Three tones: shade, half light, full light.
float ink_light(float facing) {
	return 0.60 * smoothstep(-0.01, 0.07, facing) + 0.40 * smoothstep(0.50, 0.60, facing);
}
