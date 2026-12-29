shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Rings that run out over the water from something that has just moved in it. They lie on the same waves as the sea.
// In the mesh uv is where a spot is, from -1 to 1.

#include "waves.gdshaderinc"
#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

instance uniform vec4 ring = vec4(0.0, 1.0, 0.0, 0.0); // how old it is from 0 to 1, how strong, and how many rings there are more than one
uniform vec3 foam : source_color = vec3(0.90, 0.94, 0.90);

varying float far;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 up;
	w.y = 0.015;
	far = distance(w, CAMERA_POSITION_WORLD);
	w += sea_move(w.xz, far, up);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX * 0.993, 1.0); // a hair closer, so the water never covers it
}

void fragment() {
	float r = length(UV);
	float edge = max(fwidth(r), 0.012);
	float a = atan(UV.y, UV.x);
	float wob = 0.035 * sin(a * 5.0 + ring.x * 4.0) + 0.02 * sin(a * 11.0);
	float all = 0.0;
	for (float i = 0.0; i < 3.0; i++) {
		float age = ring.x - i * 0.17;
		if (age <= 0.0 || i > ring.z + 0.5) {
			break;
		}
		float at = 0.08 + 0.86 * sqrt(age);
		float thick = 0.050 * (1.0 - age) + 0.008;
		float gaps = smoothstep(-0.75 + age * 1.1, -0.55 + age * 1.1, sin(a * 3.0 + i * 2.1) + 0.5 * sin(a * 7.0 + 1.0));
		all = max(all, (1.0 - smoothstep(thick - edge, thick + edge, abs(r + wob - at))) * (1.0 - age) * mix(1.0, gaps, age));
	}
	ALBEDO = paint_out(paint_in(foam) * min(light_above * 1.1 + light_sun * 0.42, vec3(1.0)));
	ALPHA = clamp(all * ring.y * 1.3, 0.0, 0.95) * step(r, 1.0);
}
