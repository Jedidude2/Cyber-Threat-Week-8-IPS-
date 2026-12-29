shader_type spatial;
render_mode unshaded;
// Lamps, windows and coloured bulbs on the traders' boats. Each one's own colour is in the vertices.

#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

uniform float burn : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 own = COLOR.rgb;
	vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 back = reflect(-v, n);
	// By day it is dark glass with some sky in it.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 cold = (own * 0.16 + vec3(0.02, 0.035, 0.045)) * (light_above + light_sun * 0.3);
	cold = mix(cold, mix(sky_low, sky_middle, clamp(back.y * 2.0, 0.0, 1.0)) * 0.55, 0.18 + 0.5 * rim);
	float middle = smoothstep(0.1, 0.9, dot(NORMAL, VIEW));
	ALBEDO = paint_out(mix(cold, own * (0.85 + 0.45 * middle), burn));
}
