shader_type spatial;
render_mode unshaded;
// Lamps, lanterns and strings of bulbs in Container Town. Each one's own colour is in the mesh. They come on at dusk.

#include "town_light.gdshaderinc"

void vertex() {
	TOWN_VERTEX
}

void fragment() {
	vec3 own = COLOR.rgb;
	float on = town_lamps(given.r);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 cold = own * own * (light_above * 0.85 + light_sun * (0.35 + 0.35 * smoothstep(-0.1, 0.2, dot(n, sun_direction)))); // coloured paper by day
	cold = mix(cold, sky_middle * 0.4, 0.25 * rim);
	float middle = smoothstep(0.1, 0.9, dot(NORMAL, VIEW));
	float flicker = 1.0 + 0.05 * sin(TIME * 7.0 + spot.x * 5.0) * sin(TIME * 11.0 + spot.z * 3.0);
	ALBEDO = paint_out(mix(cold, own * (1.0 + 0.7 * middle) * flicker, on));
}
