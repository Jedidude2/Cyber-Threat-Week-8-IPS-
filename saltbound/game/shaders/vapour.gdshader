shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Smoke and steam: round puffs with an inked edge that are eaten away as they get old. For bursts and streams of bits
// (CPUParticles3D). It is only as bright as the hour allows.

#include "ink.gdshaderinc"

uniform vec4 light_side : source_color = vec4(0.72, 0.70, 0.68, 1.0);
uniform vec4 dark_side : source_color = vec4(0.42, 0.41, 0.43, 1.0);
uniform float thick : hint_range(0.0, 1.0) = 0.62;
uniform float edge : hint_range(0.0, 1.0) = 0.5; // how plain the ink is

varying float own;
varying float age;
varying float faint;

float hash(vec2 p) {
	p = fract(p * vec2(0.3183, 0.3679) + 0.1);
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x * 43.7);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	own = INSTANCE_CUSTOM.x;
	age = INSTANCE_CUSTOM.y;
	faint = COLOR.a;
	float big = length(MODEL_MATRIX[0].xyz);
	vec3 middle = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(middle + vec3(VERTEX.xy * big, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float turn = own + age * 0.6;
	p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	float n = noise(p * 2.1 + own * 7.0);
	float r = length(p) + (n - 0.5) * 0.42;
	float eaten = smoothstep(0.35, 1.0, age);
	float left = 0.88 * (1.0 - 0.25 * eaten) - r;
	float hole = noise(p * 2.8 - own * 5.0 + age) - eaten * 0.92;
	if (left < 0.0 || hole < 0.0) {
		discard;
	}
	vec2 q = UV * 2.0 - 1.0;
	vec3 c = mix(paint_in(dark_side.rgb), paint_in(light_side.rgb), step(0.04, -q.y * 0.8 + q.x * 0.45 + (n - 0.5) * 0.5));
	c *= clamp(light_above * 0.75 + light_sun * 0.42, vec3(0.0), vec3(1.25));
	float ink = max(1.0 - smoothstep(0.03, 0.07, left), 1.0 - smoothstep(0.02, 0.06, hole));
	ALBEDO = paint_out(c * (1.0 - edge * 0.85 * ink));
	ALPHA = thick * faint * mix(1.0, 1.25, ink * edge);
}
