shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// What a paddle leaves behind in the water: two little whirls that turn against each other, spread and fade.

#include "waves.gdshaderinc"
#include "colour.gdshaderinc"

uniform float age : hint_range(0.0, 1.0) = 0.0;
uniform vec3 foam : source_color = vec3(0.90, 0.94, 0.90);

varying vec2 place;

void vertex() {
	place = VERTEX.xz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 up;
	w.y = 0.02;
	w += sea_move(w.xz, distance(w, CAMERA_POSITION_WORLD), up);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX * 0.994, 1.0);
}

float whirl(vec2 p, float way) {
	float r = length(p);
	float wide = 0.10 + 0.24 * sqrt(max(age, 0.0));
	float a = atan(p.y, p.x) * way;
	float line = sin(a * 2.0 + r * 30.0 - age * 13.0);
	float need = 0.15 + age * 0.95 + smoothstep(wide * 0.6, wide, r) * 1.2;
	float edge = max(fwidth(line), 0.05);
	return smoothstep(need - edge, need + edge, line);
}

void fragment() {
	ALBEDO = paint_out(paint_in(foam));
	float apart = 0.16 + 0.16 * age;
	float both = max(whirl(place - vec2(apart, 0.0), 1.0), whirl(place + vec2(apart, 0.0), -1.0));
	ALPHA = both * (1.0 - smoothstep(0.7, 1.0, age));
}
