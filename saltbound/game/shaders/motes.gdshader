shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
// Plankton under water at night. Specks of cold light that flash when somebody swims through them.
// They hang still in the water in a box round the eye. The mesh is the same sort as the rain's.

#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

uniform sampler2D stirred : filter_linear, repeat_enable, hint_default_black; // see scripts/plankton.gd
const float STIRRED = 128.0;

varying float lit;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	lit = 0.0;
	vec3 w = vec3(0.0);
	if (night.y > 0.02 && eye.y < 0.25) {
		const vec3 box = vec3(8.0, 6.0, 8.0);
		float own = COLOR.b * 6.28;
		vec3 at = VERTEX * box + 0.25 * vec3(sin(TIME * 0.31 + own), sin(TIME * 0.23 + own * 2.0), cos(TIME * 0.27 + own * 3.0));
		w = eye + mod(at - eye, box) - box * 0.5;
		float from = distance(w, eye);
		float flash = textureLod(stirred, w.xz / STIRRED, 0.0).r * exp(-abs(w.y - eye.y) * 0.5);
		float twinkle = smoothstep(0.55, 1.0, sin(TIME * (0.7 + COLOR.r) + own * 5.0));
		lit = (0.10 + 0.55 * twinkle + 1.7 * flash) * smoothstep(0.35, 0.9, from) * (1.0 - smoothstep(3.0, 4.0, from)) * step(w.y, -0.05) * night.y;
		float size = 0.0045 + 0.010 * COLOR.r * COLOR.r + 0.006 * flash;
		vec3 right = (INV_VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
		vec3 up = (INV_VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		w += (right * (UV.x - 0.5) + up * (UV.y - 0.5)) * 2.0 * size;
	}
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = lit > 0.004 ? PROJECTION_MATRIX * vec4(VERTEX, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float dab = 1.0 - smoothstep(0.35, 0.95, r);
	ALBEDO = paint_out(vec3(0.10, 0.80, 0.72) * lit * dab);
	ALPHA = dab;
}
