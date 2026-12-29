shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Something you are about to build: a drawing of it in the air, with the pen strokes running through it.

#include "colour.gdshaderinc"

uniform vec3 pen : source_color = vec3(0.35, 0.95, 0.85);
uniform float nearer = 0.995; // drawn a hair closer, so it wins against what it touches. A lot closer shows it through the deck

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * nearer, 1.0);
}

void fragment() {
	float line = abs(fract((spot.x + spot.y * 1.3 + spot.z) * 7.0 - TIME * 0.5) - 0.5) * 2.0;
	float w = fwidth(line);
	float stroke = smoothstep(0.62 - w, 0.62 + w, line);
	float rim = smoothstep(0.35, 0.85, 1.0 - abs(dot(NORMAL, VIEW)));
	ALBEDO = paint_out(paint_in(pen));
	ALPHA = clamp(0.20 + 0.40 * stroke + 0.45 * rim, 0.0, 0.92);
}
