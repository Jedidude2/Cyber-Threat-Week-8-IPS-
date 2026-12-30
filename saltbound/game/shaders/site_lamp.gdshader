shader_type spatial;
render_mode unshaded, ambient_light_disabled, shadows_disabled;
// The glass of a lamp out at sea. "lit" is 0 for dull glass and 1 for a lamp that burns.

#include "ink.gdshaderinc"

uniform float lit : hint_range(0.0, 1.0) = 0.0;
uniform vec3 lamp_colour : source_color = vec3(1.0, 0.86, 0.58);
uniform float rings = 0.0; // how many rings of glass to a metre, for the big lens

varying vec3 own;

void vertex() {
	own = VERTEX;
}

void fragment() {
	float rim = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec3 day = ink_air(n, 20.0) + light_sun * 0.35 * max(dot(n, sun_direction), 0.0);
	vec3 dull = lamp_colour * mix(0.10, 0.55, smoothstep(0.15, 0.95, rim)) * day;
	float line = rings > 0.0 ? smoothstep(0.30, 0.42, abs(fract(own.y * rings) - 0.5)) : 0.0;
	dull = mix(dull, day * vec3(0.55, 0.72, 0.72), 0.35 * line);
	dull *= mix(1.0, 0.30, smoothstep(0.35, 0.10, rim));
	vec3 hot = mix(lamp_colour * 1.7, vec3(2.8, 2.5, 1.9), smoothstep(0.30, 0.85, rim)) * mix(1.0, 0.72, line);
	ALBEDO = paint_out(mix(dull, hot, lit));
}
