shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled, shadows_disabled, ambient_light_disabled;
// Sea water in something small: a tub, or the live well. You look down through it at what swims in there.
// In the mesh uv is where a spot is, in metres, and UV2.x runs from the middle to the edge.

#include "ink.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap_anisotropic, repeat_enable; // red: white strokes, green: ink, blue: height
uniform vec3 deep : source_color = vec3(0.05, 0.36, 0.42);
uniform vec3 shallow : source_color = vec3(0.36, 0.82, 0.76);
uniform vec3 foam : source_color = vec3(0.92, 0.96, 0.92);
uniform float pattern = 1.6; // metres that one picture of strokes covers
uniform float cover : hint_range(0.0, 1.0) = 0.30;
uniform float stir : hint_range(0.0, 1.0) = 0.15; // 1 is just after a splash

void fragment() {
	vec2 p = UV;
	float t = TIME;
	vec2 slosh = vec2(sin(t * 0.7 + p.y * 5.0), cos(t * 0.6 + p.x * 5.0)) * (0.012 + 0.05 * stir);
	vec3 marks = texture(strokes, (p + slosh) / pattern + vec2(t * 0.012, t * 0.008)).rgb;
	vec3 other = texture(strokes, (p.yx - slosh) / (pattern * 0.7) - vec2(t * 0.010, 0.3)).rgb;
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	vec3 c = mix(paint_in(deep), paint_in(shallow), ink_steps(clamp(marks.b * 0.6 + other.b * 0.5, 0.0, 0.999), 4.0));
	float rim = smoothstep(0.93 - 0.05 * marks.b, 0.96 - 0.05 * marks.b, UV2.x);
	float white = max(smoothstep(0.35, 0.6, marks.r) * 0.9, max(rim, smoothstep(0.62 - stir * 0.35, 0.72 - stir * 0.35, other.b * marks.b * 1.9)));
	c = mix(c, paint_in(foam), white);
	ALBEDO = paint_out(c);
	ALPHA = clamp(max(mix(0.75, cover, smoothstep(0.10, 0.65, facing)), white * 0.92), 0.0, 1.0);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(vec3(0.0, 1.0, 0.0), 1.0, LIGHT_COLOR, 0.62);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, 0.5 * ATTENUATION);
	}
}
