// How light falls on Container Town. tools/make_town.py worked out beforehand how much of the sky each corner sees and how
// much the lamps and lanterns near it give, so a whole street of them costs nothing.

#include "ink.gdshaderinc"

varying vec3 spot;
varying vec3 facing;
varying float high;
varying vec4 given; // red: sky, green: lamps, blue: glows by itself after dark, alpha: how old the paint is
varying float corner; // 0 where the steel is ridged, or where a lamp burns day and night

const vec3 LAMP = vec3(1.0, 0.60, 0.27) * 5.6;

#define TOWN_VERTEX \
	spot = VERTEX; \
	facing = NORMAL; \
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; \
	given = CUSTOM0; \
	corner = COLOR.a;

// The lamps come on at dusk. Deep inside the ship, where no daylight comes, they always burn.
float town_lamps(float sky) {
	return max(smoothstep(0.02, 0.22, night.x), 1.0 - smoothstep(0.0, 0.16, sky));
}

vec3 town_day(vec3 n, float sun) {
	float sky = given.r;
	vec3 air = ink_air(n, high) * mix(0.10, 1.0, sky);
	vec3 day = ink_sum(air, vec3(sun * smoothstep(0.02, 0.16, sky)));
	float lamps = given.g * given.g * 5.5 * town_lamps(sky); // written down as a root, so that dim light keeps its steps
	return day + ink_lamp_on(day + vec3(0.02), LAMP, lamps);
}
