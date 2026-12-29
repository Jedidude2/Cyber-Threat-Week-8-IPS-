shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Water that boils with small fish. It lies on the same waves as the sea. In the mesh uv is where a spot is, in metres,
// and UV2.x runs from the middle to the rim.

#include "waves.gdshaderinc"
#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform vec3 foam : source_color = vec3(0.92, 0.96, 0.93);
uniform vec3 dark : source_color = vec3(0.02, 0.10, 0.14);

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 up;
	w.y = 0.03;
	w += sea_move(w.xz, distance(w, CAMERA_POSITION_WORLD), up);
	float t = TIME;
	w.y += amount * (1.0 - UV2.x) * 0.10 * sin(UV.x * 2.3 + t * 5.0) * sin(UV.y * 2.9 - t * 6.1); // it heaves
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX * 0.990, 1.0);
}

void fragment() {
	vec2 p = UV;
	float t = TIME;
	float a = sin(p.x * 3.7 + t * 5.3 + sin(p.y * 2.1 - t * 3.7) * 1.7) * sin(p.y * 3.1 - t * 6.4 + sin(p.x * 2.6 + t * 2.9) * 1.6);
	float b = sin(p.x * 8.3 - t * 7.9 + sin(p.y * 5.7 + t * 4.1)) * sin(p.y * 7.1 + t * 8.8 + sin(p.x * 6.1));
	float blob = a * 0.65 + b * 0.45;
	float need = mix(1.3, 0.30 + 0.75 * UV2.x * UV2.x, amount);
	float edge = max(fwidth(blob), 0.03);
	float white = smoothstep(need - edge, need + edge, blob);
	float under = smoothstep(need - 0.55, need - 0.30, blob) * (1.0 - UV2.x) * 0.55; // backs of fish, just below
	vec3 lit = min(light_above * 1.15 + light_sun * 0.45, vec3(1.0));
	ALBEDO = paint_out(mix(paint_in(dark), paint_in(foam), white) * lit);
	ALPHA = max(white * 0.95, under * amount) * step(0.02, amount) * (1.0 - smoothstep(0.92, 1.0, UV2.x));
}
