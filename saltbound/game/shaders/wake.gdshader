shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// White water round something that cuts the surface, such as a fin. It lies on the same waves as the sea.
// The mesh is made in workshop/build/shark.gd and has two parts, told apart by UV2.x:
// 0, the two strokes behind the fin: u runs back from the fin, v goes across the stroke.
// 1, a patch of churning water round the body: uv is where it is, in metres, and UV2.y runs from the middle to the rim.

#include "waves.gdshaderinc"
#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

uniform float amount : hint_range(0.0, 1.0) = 1.0; // the strokes
uniform float churn : hint_range(0.0, 1.0) = 0.0; // the patch
uniform vec3 foam : source_color = vec3(0.90, 0.94, 0.90);

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 up;
	w.y = 0.02;
	w += sea_move(w.xz, distance(w, CAMERA_POSITION_WORLD), up);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX * 0.994, 1.0); // a hair closer, so the water never covers it
}

void fragment() {
	ALBEDO = paint_out(hour_foam(paint_in(foam)));
	float t = TIME;
	if (UV2.x > 0.5) {
		// Blobs that break up and join again, fewer towards the rim.
		vec2 p = UV;
		float blob = sin(p.x * 9.0 + t * 6.1 + sin(p.y * 5.0 - t * 4.3) * 1.6) * sin(p.y * 7.0 - t * 7.7 + sin(p.x * 6.0 + t * 3.7) * 1.5);
		float need = mix(1.25, 0.12 + 0.9 * UV2.y * UV2.y, churn);
		float edge = max(fwidth(blob), 0.03);
		ALPHA = smoothstep(need - edge, need + edge, blob) * step(0.02, churn);
	} else {
		float across = abs(UV.y - 0.5) * 2.0;
		float ripple = 0.5 + 0.28 * sin(UV.x * 31.0 - t * 11.0) + 0.22 * sin(UV.x * 57.0 - t * 17.0 + UV.y * 4.0);
		float reach = (1.05 - UV.x) * mix(0.45, 1.0, ripple) * amount;
		float edge = max(fwidth(across), 0.02);
		float gaps = smoothstep(0.10, 0.16, ripple + (1.0 - UV.x) * 0.5);
		ALPHA = (1.0 - smoothstep(reach - edge, reach + edge, across)) * gaps * step(0.02, amount);
	}
}
