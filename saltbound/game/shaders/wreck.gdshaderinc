// The shipwreck's paint. Old steel that has peeled and rusted, grown over below the tide line, and dark indoors.
//
// tools/make_wreck.py works out the light for every corner of every mesh and hides it in the mesh:
//   COLOR    rgb the colour it was painted, a how much of the sky reaches it
//   CUSTOM0  x what the lamps along the cable give it, y how far along the cable those lamps are, z how much has rusted, w what the open hatch adds

#include "ink.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable; // the sea's, for light that dances
uniform sampler2D growth : filter_linear_mipmap_anisotropic, repeat_enable; // red: tone, green: where weed grows first, blue: barnacles
uniform vec3 lamp_colour : source_color = vec3(1.0, 0.72, 0.36);
uniform float lamp_strength = 1.0;
uniform float power = 0.0; // how far along the cable the lamps are lit. scripts/wreck_power.gd moves it
uniform float opened : hint_range(0.0, 1.0) = 0.0; // the hatch cover has gone
uniform float darkest = 0.045; // so nobody is ever quite blind
uniform float murk_depth = 0.055;

varying vec3 spot; // in the world
varying vec3 way; // the way it faces, in the world
varying float sky_here;
varying float lamp_here;
varying float age;

// Goes inside vertex(), because nothing else may fill these in.
#define WRECK_VERTEX \
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; \
	way = mat3(MODEL_MATRIX) * NORMAL; \
	sky_here = clamp(COLOR.a + CUSTOM0.w * CUSTOM0.w * opened, 0.0, 1.0); \
	lamp_here = CUSTOM0.x * CUSTOM0.x * smoothstep(CUSTOM0.y - 0.012, CUSTOM0.y + 0.012, power); \
	age = CUSTOM0.z;

vec2 wreck_side(vec3 p, vec3 n) {
	vec3 a = abs(n);
	return a.y > a.x && a.y > a.z ? p.xz : (a.x > a.z ? p.zy : p.xy);
}

// Weed, barnacles, silt and the wet band along the tide line, laid over whatever is there.
vec3 wreck_overgrown(vec3 c, vec3 n) {
	float tide = 0.16 + 0.07 * sin(spot.x * 1.3 + spot.z * 0.7) + 0.05 * sin(spot.z * 3.1 - spot.x * 1.1);
	float under = tide - spot.y; // metres below the tide line
	if (under < -0.3) {
		return c;
	}
	vec3 g = texture(growth, wreck_side(spot, n) / 2.5).rgb;
	float light = smoothstep(0.06, 0.55, sky_here);
	c *= mix(1.0, 0.62, smoothstep(-0.16, -0.10, under + (g.g - 0.5) * 0.10)); // wet
	float cover = smoothstep(-0.02, 0.30, under) * mix(0.80, 0.40, smoothstep(0.5, 4.5, under)) * mix(0.10, 1.0, light);
	float w = clamp(fwidth(g.g), 0.02, 0.4);
	float grown = smoothstep(-w, w, cover - 1.0 + g.g);
	vec3 weed = mix(vec3(0.020, 0.055, 0.018), vec3(0.125, 0.180, 0.035), ink_steps(clamp(g.r, 0.0, 0.99), 3.0));
	weed = mix(weed, mix(vec3(0.075, 0.035, 0.030), vec3(0.260, 0.110, 0.085), g.r), smoothstep(2.0, 6.5, under) * 0.75); // redder further down
	float edge = 1.0 - smoothstep(0.0, w + 0.035, abs(cover - 1.0 + g.g));
	c = mix(c, weed, grown);
	c *= 1.0 - 0.7 * edge * step(0.02, cover);
	float shell = g.b * smoothstep(-0.12, 0.02, under) * (1.0 - smoothstep(1.2, 3.2, under)) * mix(0.35, 1.0, light);
	c = mix(c, vec3(0.62, 0.58, 0.46) * smoothstep(0.30, 0.62, g.b) + 0.02, smoothstep(0.16, 0.30, shell));
	float silt = smoothstep(0.60, 0.86, n.y + (g.g - 0.5) * 0.35) * smoothstep(0.0, 0.8, under);
	c = mix(c, vec3(0.300, 0.255, 0.150) * mix(0.72, 1.05, ink_steps(clamp(g.r, 0.0, 0.99), 3.0)), silt * 0.88);
	return c * mix(vec3(1.0), vec3(0.62, 0.92, 0.92), smoothstep(0.0, 3.0, under));
}

// Sunlight thrown about by the waves, on anything the sky can see near the water.
float wreck_dance(vec3 n) {
	vec2 q = wreck_side(spot, n);
	vec2 drift = vec2(TIME * 0.05, TIME * 0.035);
	float web = max(texture(strokes, q / 6.0 + drift).r, texture(strokes, q.yx / 8.0 - drift).r);
	float below = (1.0 - smoothstep(-0.4, 0.0, spot.y)) * smoothstep(-9.0, -2.0, spot.y);
	float above = smoothstep(-0.2, 0.1, spot.y) * (1.0 - smoothstep(0.4, 3.4, spot.y)) * (1.0 - smoothstep(0.1, 0.7, n.y));
	return web * max(below * 1.1, above * 0.75) * smoothstep(0.10, 0.60, sky_here);
}

// How much daylight is left where little of the sky can be seen. "reach" is 1 out in the open.
vec3 wreck_air(vec3 n, float reach) {
	vec3 air = ink_air(n, spot.y);
#ifdef SCREEN_COLOURS
	return air * mix(pow(max(reach, 0.0), 1.0 / 2.2), reach, flat_light); // the browser adds light up as screen colours, except in the evening
#else
	// A dry room high above the water, like the bridge with its windows all round, keeps more of the day.
	float dry = smoothstep(2.6, 4.2, spot.y) * (1.0 - smoothstep(0.25, 0.6, reach));
	return air * mix(reach, 0.22 + 0.9 * pow(max(reach, 0.0), 0.58), dry);
#endif
}

// The lamps along the cable. They were worked out beforehand, so they cost nothing and light every wall at once.
vec3 wreck_lamps(vec3 c, vec3 n) {
	float l = lamp_here * lamp_strength;
	l = mix(l, ink_steps(clamp(l * 0.72, 0.0, 0.999), 6.0) / 0.72, 0.45); // a hint of steps
#ifdef SCREEN_COLOURS
	vec3 lamp = paint_in(lamp_colour) * l * 1.7;
	vec3 day = ink_air(n, spot.y) * max(sky_here, darkest) * 1.6;
	return paint_out(c * (day + lamp)) - paint_out(c * day);
#else
	return c * lamp_colour * l * 1.7;
#endif
}

// Under water the far side of a dark room stays dark. The ordinary haze would make it glow.
vec4 wreck_murk(float far, vec3 eye) {
	float wet = smoothstep(0.02, -0.08, eye.y);
	float thick = 1.0 - exp(-far * murk_depth);
	vec3 haze = light_under * ink_deep(eye.y) * vec3(0.026, 0.092, 0.130) * mix(0.07, 1.0, smoothstep(0.02, 0.55, sky_here));
	return vec4(paint_out(haze), thick * wet);
}

vec3 wreck_day(vec3 n, float sun) {
	float reach = max(sky_here, darkest);
	sun *= smoothstep(0.12, 0.50, sky_here) * mix(0.35, 1.0, smoothstep(-5.0, 0.0, spot.y));
	vec3 day = wreck_air(n, reach) + light_sun * sun;
#ifdef SCREEN_COLOURS
	day = mix(day, paint_out(ink_air(n, spot.y) * reach + paint_in(light_sun) * 0.6976 * sun), flat_light);
#endif
	return day;
}
