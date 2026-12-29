shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled, shadows_disabled, ambient_light_disabled;
// A flat pane of glass: hardly there, with painted streaks that slide along it as you walk past.
// The mesh gives where a spot is in metres as UV.

#include "ink.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.86, 0.96, 0.96);
uniform float cover : hint_range(0.0, 1.0) = 0.05;
uniform float streaks : hint_range(0.0, 1.0) = 0.26;

void fragment() {
	vec3 v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float slide = UV.x * 0.95 + UV.y * 0.62 + (v.x + v.z) * 0.9 + v.y * 0.5;
	float s = fract(slide * 0.62);
	float broad = smoothstep(0.20, 0.22, s) * (1.0 - smoothstep(0.34, 0.36, s));
	float thin = smoothstep(0.40, 0.41, s) * (1.0 - smoothstep(0.435, 0.445, s));
	float worn = 0.75 + 0.25 * sin(UV.y * 31.0 + UV.x * 17.0);
	float side_on = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = tint;
	float see = clamp(cover + streaks * max(broad * 0.62, thin) * worn + 0.35 * smoothstep(0.72, 1.0, side_on), 0.0, 0.8);
#ifndef SCREEN_COLOURS
	see = pow(see, 1.35);
#endif
	ALPHA = see;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(vec3(0.0, 1.0, 0.0), 1.0, LIGHT_COLOR, 0.8);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, 0.5 * ATTENUATION);
	}
}
