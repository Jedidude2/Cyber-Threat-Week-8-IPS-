// The full version adds light up the way real light adds up. The browser version works in screen colours instead,
// where the same sums come out differently. Every colour passes through these two, so both versions look the same.

#ifndef COLOUR
#define COLOUR

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define SCREEN_COLOURS
#endif

vec3 paint_in(vec3 c) { // a texture or a chosen colour, on its way in
#ifdef SCREEN_COLOURS
	return pow(max(c, vec3(0.0)), vec3(2.2));
#else
	return c;
#endif
}

vec3 paint_out(vec3 c) { // a finished colour, or an amount of light, on its way out
#ifdef SCREEN_COLOURS
	return pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
#else
	return max(c, vec3(0.0)); // one broken colour would become a white ball, because bright things glow
#endif
}

#endif
