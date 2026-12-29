shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// One bubble, drawn as a ring of ink with a bright side and a glint. It faces you, wobbles as it rises, and is gone at the surface.

#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

varying float gone;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float big = length(MODEL_MATRIX[0].xyz);
	float own = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453) * 6.28;
	at.xz += 0.05 * vec2(sin(TIME * 5.0 + own), cos(TIME * 4.3 + own * 2.0));
	gone = smoothstep(0.10, -0.15, at.y);
	vec2 squash = vec2(1.0 + 0.14 * sin(TIME * 7.0 + own), 1.0 - 0.14 * sin(TIME * 7.0 + own));
	vec3 eye = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	gone *= smoothstep(0.22, 0.50, -eye.z); // never right in front of your eyes
	MODELVIEW_MATRIX = mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(eye, 1.0));
	VERTEX = vec3(VERTEX.xy * squash * big, 0.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float w = max(fwidth(r), 0.02);
	float inside = 1.0 - smoothstep(0.92 - w, 0.92 + w, r);
	float rim = smoothstep(0.66 - w, 0.72 + w, r) * inside;
	float shine = smoothstep(0.35, 0.8, r) * smoothstep(0.1, 0.7, -p.y - p.x * 0.5) * inside;
	float glint = 1.0 - smoothstep(0.13, 0.13 + w * 2.0, distance(p, vec2(-0.34, -0.40)));
	vec3 water = light_under * vec3(0.55, 1.05, 1.15) + light_above * 0.25;
	vec3 c = mix(water, water * 0.10, rim * 0.75);
	c = mix(c, water * 2.2 + 0.03, max(shine * (1.0 - rim) * 0.6, glint));
	ALBEDO = paint_out(c);
	ALPHA = max(max(rim * 0.85, glint), inside * 0.14 + shine * 0.35) * gone;
}
