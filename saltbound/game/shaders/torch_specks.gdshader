shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
// Specks in the beam of the torch on your own head: bits that drift in the water, and a little dust in the air.
// They hang still in the world, in a box round your eye. The mesh is the same sort as the rain's. scripts/head_torch.gd sets it.

#include "colour.gdshaderinc"

uniform float amount = 0.0;
uniform float wet = 0.0; // 1 under water
uniform vec3 way = vec3(0.0, 0.0, -1.0); // where the beam points, as the eye sees it

varying float bright;

void vertex() {
	bright = 0.0;
	vec3 v = vec3(0.0);
	if (amount > 0.01) {
		vec3 box = mix(vec3(4.0, 3.0, 4.0), vec3(6.0, 4.5, 6.0), wet);
		float own = COLOR.b * 6.28;
		vec3 at = VERTEX * box + vec3(TIME * 0.05, -TIME * 0.025, TIME * 0.02) + 0.18 * vec3(sin(TIME * 0.41 + own), sin(TIME * 0.33 + own * 2.0), cos(TIME * 0.37 + own * 3.0));
		vec3 eye = CAMERA_POSITION_WORLD;
		vec3 w = eye + mod(at - eye, box) - box * 0.5;
		v = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
		float far = max(length(v), 0.01);
		bright = smoothstep(0.900, 0.965, dot(v / far, way)) * smoothstep(0.30, 0.70, far) * (1.0 - smoothstep(box.x * 0.34, box.x * 0.5, far));
		bright *= amount * mix(step(0.55, COLOR.r) * 0.22, 0.45 + 0.55 * COLOR.r, wet) / (0.6 + far * 0.5);
		float size = 0.0016 + 0.0050 * COLOR.r * COLOR.r * COLOR.r * mix(0.5, 1.0, wet);
		v.xy += (UV - 0.5) * 2.0 * size;
	}
	VERTEX = v;
	POSITION = bright > 0.004 ? PROJECTION_MATRIX * vec4(v, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float dab = 1.0 - smoothstep(0.35, 0.95, length(UV - 0.5) * 2.0);
	ALBEDO = paint_out(vec3(1.0, 0.86, 0.64) * bright * dab);
	ALPHA = dab;
}
