// Light on things in your hands. They fill a good part of the screen, so their light is added up to come out the same in
// both versions at every hour. For the hands and the tools (solid.gdshaderinc) and for a fish you hold.
// Include ink.gdshaderinc first.

vec3 held_day(vec3 n, float y, vec3 _light_colour, float sun) {
	return ink_air(n, y) + light_sun * sun;
}

// The browser version draws each lamp by itself and lays it over the daylight in screen colours, where the same lamp would
// count for far too much. So work out how much brighter the lamp makes the daylight, and add only that.
vec3 held_lamp(vec3 n, float y, vec3 light_colour, float amount) {
	vec3 lamp = light_colour / PI * amount * 0.45; // you are often right beside a lantern, and would see nothing but glare
#ifdef SCREEN_COLOURS
	vec3 day = ink_air(n, y) + light_sun * ink_light(dot(n, sun_direction));
	return paint_in(paint_out(day + lamp) - paint_out(day));
#else
	return lamp;
#endif
}
