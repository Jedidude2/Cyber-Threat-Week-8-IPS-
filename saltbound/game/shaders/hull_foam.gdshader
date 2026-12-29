shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// White water along the sides of the raft while it moves. One strip for each open side of a floor piece, lying on the waves.
// The custom numbers say how hard the water is pushed up there, how fast it runs along, and where the strip starts.

#include "waves.gdshaderinc"
#include "colour.gdshaderinc"

uniform vec3 foam : source_color = vec3(0.90, 0.94, 0.90);

varying float amount;
varying float along;
varying float start;

void vertex() {
	amount = INSTANCE_CUSTOM.r;
	along = INSTANCE_CUSTOM.g;
	start = INSTANCE_CUSTOM.b;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 up;
	w.y = 0.03;
	w += sea_move(w.xz, distance(w, CAMERA_POSITION_WORLD), up);
	w.y += amount * 0.10 * (1.0 - UV.y); // it piles up against the side
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX * 0.994, 1.0);
}

void fragment() {
	ALBEDO = paint_out(paint_in(foam));
	float s = UV.x * 1.5 + start * 1.5;
	float t = TIME;
	float wob = 0.5 + 0.27 * sin(s * 7.0 + t * 5.0 * along + 1.5 * sin(s * 2.3)) + 0.23 * sin(s * 15.0 + t * 8.0 * along - t * 2.0);
	float reach = amount * (0.35 + 0.75 * wob);
	float edge = max(fwidth(UV.y), 0.03);
	float body = 1.0 - smoothstep(reach - edge, reach + edge, UV.y);
	float holes = smoothstep(0.30, 0.40, 0.5 + 0.5 * sin(s * 21.0 + UV.y * 9.0 + t * 3.0) * sin(UV.y * 17.0 - t * 6.0 + s * 5.0) + (1.0 - UV.y / max(reach, 0.01)) * 0.55);
	ALPHA = body * holes * step(0.05, amount);
}
