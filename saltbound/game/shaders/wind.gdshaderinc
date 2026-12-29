// The wind, for anything it moves. Weather.wind_at and Weather.gust_at in scripts/weather.gd work out the same.

#ifndef WIND
#define WIND

#include "hour.gdshaderinc"

// 0 between gusts and 1 in the middle of one. They run with the wind.
float gust(vec2 p) {
	vec2 q = p - wind.zw;
	float a = sin(q.x * 0.041 + q.y * 0.017 + 1.3 * sin(q.y * 0.023)) * sin(q.y * 0.037 - q.x * 0.013 + 1.7 * sin(q.x * 0.019));
	float b = sin(q.x * 0.093 - q.y * 0.071 + 2.0 * sin(q.y * 0.031 + 1.0));
	return smoothstep(0.05, 0.75, a * 0.8 + b * 0.35);
}

// How hard it is raining at a spot, 0 to 1.
float rain_at(vec2 p) {
	return squall.w * (1.0 - smoothstep(squall.z * 0.70, squall.z, distance(p, squall.xy)));
}

#endif
