shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// A thin film of oil on the water over something that went down. It lies on the same waves as the sea, and its colours slide.
// The mesh is made in workshop/build/sites.gd. UV.x is how far out each point is, from 0 in the middle to 1.

#include "waves.gdshaderinc"
#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable; // the sea's pen strokes. Blue is a soft noise

varying vec2 still;
varying vec3 seen;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	still = w.xz;
	vec3 up;
	w.y = 0.02;
	w += sea_move(w.xz, distance(w, CAMERA_POSITION_WORLD), up);
	seen = w - CAMERA_POSITION_WORLD;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX * 0.998, 1.0); // a hair closer, so the water never covers it
}

void fragment() {
	float t = TIME;
	vec2 drift = vec2(t * 0.0035, -t * 0.0025);
	float a = texture(strokes, still / 58.0 + drift).b;
	float b = texture(strokes, still.yx / 21.0 - drift * 2.0 + a * 0.10).b;
	float thick = a * 0.70 + b * 0.30;
	float there = smoothstep(0.0, 0.16, (1.0 - UV.x) * 1.25 - (1.0 - thick) * 0.72); // its edge is bitten into by the current
	float band = fract(thick * 4.2 - UV.x * 1.1);
	vec3 c = 0.5 + 0.5 * cos(6.2832 * (floor(band * 6.0) / 6.0 + vec3(0.02, 0.36, 0.66)));
	c = mix(vec3(0.62), c, 0.72);
	float line = 1.0 - smoothstep(0.0, 0.10, abs(fract(band * 6.0) - 0.5) * 2.0 - 0.86);
	float flat_on = 1.0 - abs(normalize(seen).y); // you see it best when you look across the water
	ALBEDO = paint_out(hour_foam(paint_in(c)));
	ALPHA = there * (0.20 + 0.32 * flat_on) * mix(1.0, 0.72, line) * (1.0 - smoothstep(0.86, 1.0, UV.x));
}
