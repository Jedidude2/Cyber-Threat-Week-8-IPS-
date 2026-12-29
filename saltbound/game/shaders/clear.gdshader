shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled, shadows_disabled, ambient_light_disabled;
// Clear plastic: a pale skin, brighter where it turns away from you, with a hard streak of sun on it.
// The ink outline can't see clear things, so "line" draws one here. Only use it on round shapes.

#include "ink.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.80, 0.94, 0.95);
uniform float cover : hint_range(0.0, 1.0) = 0.20;
uniform float line : hint_range(0.0, 1.0) = 0.0;
uniform float drops : hint_range(0.0, 1.0) = 0.22;

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	float streak = smoothstep(0.90, 0.93, dot(reflect(-normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), n), sun_direction));
	float drop = step(0.94, fract(sin(floor(UV.x * 34.0) * 12.9 + floor(UV.y * 46.0) * 78.2) * 437.5));
	float see = clamp(cover + 0.45 * smoothstep(0.45, 0.95, rim) + 0.55 * streak + drops * drop, 0.0, 0.9);
#ifndef SCREEN_COLOURS
	see = pow(see, 1.7); // pale over dark comes out paler here than it does in a browser
#endif
	float ink = line * smoothstep(0.62, 0.70, rim);
	ALBEDO = paint_out(mix(paint_in(tint), vec3(0.002, 0.003, 0.005), ink));
	ALPHA = max(see, ink * 0.95);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(vec3(0.0, 1.0, 0.0), 1.0, LIGHT_COLOR, 0.8);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, 0.5 * ATTENUATION);
	}
}
