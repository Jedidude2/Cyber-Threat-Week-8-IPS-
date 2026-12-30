shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// A film of oil, blood or fish on the water, or a stain on the boards. It grows from the middle in lobes with a thin rim, and on
// the water it creeps about. slick.gd turns the dials. The mesh is a flat square, one metre wide, that slick.gd makes bigger.

#include "waves.gdshaderinc"
#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

uniform vec4 colour : source_color = vec4(0.3, 0.2, 0.1, 0.7);
uniform float much : hint_range(0.0, 1.0) = 0.0;
uniform float on_water = 1.0;
uniform float seed = 0.0;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (on_water > 0.5) {
		vec3 up;
		w.y = 0.02;
		w += sea_move(w.xz, distance(w, CAMERA_POSITION_WORLD), up);
	}
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX * 0.995, 1.0); // a hair closer, so that what it lies on never covers it
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float a = atan(p.y, p.x + 0.00001);
	float t = TIME * 0.25 * on_water;
	float lobes = 0.13 * sin(a * 3.0 + seed + t) + 0.09 * sin(a * 5.0 - seed * 1.7 - t * 1.3) + 0.05 * sin(a * 11.0 + seed * 3.1);
	float r = length(p) / max(0.80 * much, 0.001);
	float edge = max(fwidth(r), 0.012);
	float inside = 1.0 - smoothstep(1.0 + lobes - edge, 1.0 + lobes + edge, r);
	float rim = smoothstep(0.80 + lobes, 0.97 + lobes, r);
	float streak = smoothstep(0.55, 0.75, sin(p.x * 9.0 + 2.0 * sin(p.y * 4.0 + seed) + t) * 0.5 + 0.5) * on_water * (1.0 - rim);
	vec3 c = paint_in(colour.rgb);
	c = mix(c, c * 0.55, rim * 0.7);
	c = mix(c, c * 1.5 + 0.03, streak * 0.35);
	ALBEDO = paint_out(hour_foam(c));
	ALPHA = inside * colour.a * mix(0.8, 1.0, rim);
}
