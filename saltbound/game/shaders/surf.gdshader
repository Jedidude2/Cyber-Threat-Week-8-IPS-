shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// White water that surges round sea rocks. It lies on the same waves as the sea.
// The mesh is made in workshop/build/nature.gd. UV.x is how far each point is from the rock, in metres.

#include "waves.gdshaderinc"
#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable; // the sea's pen strokes. Blue is a soft noise
uniform vec3 foam : source_color = vec3(0.90, 0.94, 0.90);
uniform float reach = 2.6; // metres

varying vec2 still;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	still = w.xz;
	vec3 up;
	w.y = 0.03;
	w += sea_move(w.xz, distance(w, CAMERA_POSITION_WORLD), up);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX * 0.997, 1.0); // a hair closer, so the water never covers it
}

void fragment() {
	float far = UV.x;
	float t = TIME;
	float place = texture(strokes, still / 31.0).b * 9.0;
	float surge = 0.5 + 0.5 * sin(t * 0.95 + place);
	float a = texture(strokes, still / 5.0 + vec2(t * 0.021, -t * 0.013)).b;
	float b = texture(strokes, still.yx / 3.1 - vec2(t * 0.017, t * 0.029)).b;
	float blob = a * 0.55 + b * 0.45;
	// thick against the rock, thin lace further out, and the lace comes and goes with the swell
	float need = mix(0.36, 0.72, smoothstep(0.0, mix(0.5, 1.5, surge), far));
	need += 0.35 * smoothstep(mix(1.0, 1.7, surge), mix(1.7, reach, surge), far);
	float edge = max(fwidth(blob), 0.015);
	float white = smoothstep(need - edge, need + edge, blob);
	// a thin line that washes back off the rock
	float line = fract(t * 0.11 + place * 0.16) * reach;
	float w = max(fwidth(far) * 1.2, 0.05);
	white = max(white, (1.0 - smoothstep(w * 0.5, w, abs(far - line + (a - 0.5) * 1.3))) * smoothstep(0.47, 0.52, b) * (1.0 - line / reach));
	ALBEDO = paint_out(hour_foam(paint_in(foam)));
	ALPHA = white * (1.0 - smoothstep(reach * 0.85, reach, far));
}
