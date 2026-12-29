shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// What you see when somebody looks at you with a torch on their head. It always faces you, and is brightest straight in the beam.

#include "colour.gdshaderinc"

instance uniform float strength = 0.0;

varying float bright;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - at;
	float far = max(length(to_eye), 0.01);
	float into = dot(to_eye / far, -normalize(MODEL_MATRIX[2].xyz));
	bright = strength * (0.30 * smoothstep(-0.1, 0.5, into) + 0.9 * smoothstep(0.80, 1.0, into)) * smoothstep(0.6, 2.0, far);
	vec3 eye = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	float size = (0.16 + 0.018 * far) * (0.5 + 0.8 * smoothstep(0.5, 1.0, into));
	VERTEX = eye + vec3(VERTEX.xy * 2.0 * size, 0.08);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float glow = pow(max(1.0 - r, 0.0), 2.4) * 0.7 + smoothstep(0.24, 0.16, r);
	float rays = pow(max(1.0 - abs(p.x * p.y) * 28.0, 0.0), 2.0) * pow(max(1.0 - r, 0.0), 1.6) * 0.5;
	ALBEDO = paint_out(vec3(1.0, 0.82, 0.54) * (glow + rays) * bright);
}
