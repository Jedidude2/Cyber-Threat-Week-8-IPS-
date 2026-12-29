shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// A four pointed glint that winks now and then on something worth picking up. Bigger from further off, so that it catches your eye.

#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

uniform float every = 3.4; // seconds
uniform float size = 0.10; // metres, close up
uniform vec3 colour : source_color = vec3(1.0, 0.90, 0.62);

varying float wink;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - at;
	float far = length(to);
	float t = fract(TIME / every + fract(sin(at.x * 12.9 + at.z * 78.2) * 437.5));
	wink = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.05, 0.17, t)) * smoothstep(0.35, 0.9, far) * (1.0 - smoothstep(24.0, 34.0, far));
	float s = size * (0.6 + far * 0.16) * (0.35 + 0.65 * wink);
	vec3 x = INV_VIEW_MATRIX[0].xyz * s;
	vec3 y = INV_VIEW_MATRIX[1].xyz * s;
	vec3 p = at + to / max(far, 0.01) * min(0.12, far * 0.3) + x * VERTEX.x + y * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float star = 1.0 - smoothstep(0.010, 0.026, q.x * q.y + 0.012 * dot(q, q));
	float heart = 1.0 - smoothstep(0.05, 0.16, length(q));
	float day = mix(1.0, 0.45, night.x);
	ALBEDO = paint_out(paint_in(colour) * day);
	ALPHA = clamp(star + heart, 0.0, 1.0) * wink;
}
