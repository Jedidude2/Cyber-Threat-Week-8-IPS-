shader_type spatial;
// Small lights in the water that only show at night, round something worth finding. "amount" is how much of it there is.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 colour : source_color = vec3(0.30, 1.0, 0.78);

varying vec2 spot;

float rnd(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	spot = VERTEX.xz;
	VERTEX.y += 0.10 * sin(TIME * 0.9 + VERTEX.x * 0.5) + 0.08 * sin(TIME * 1.3 + VERTEX.z * 0.6);
}

void fragment() {
	float far = length(spot) / 13.0;
	float edge = 1.0 - smoothstep(0.25, 1.0, far);
	vec2 cell = floor(spot * 1.6);
	vec2 in_cell = fract(spot * 1.6) - 0.5;
	float luck = rnd(cell);
	vec2 off = (vec2(rnd(cell + 3.1), rnd(cell + 7.7)) - 0.5) * 0.6;
	float dot_there = 1.0 - smoothstep(0.05, 0.05 + 0.11 * luck, length(in_cell - off));
	float blink = 0.5 + 0.5 * sin(TIME * (0.8 + luck * 1.6) + luck * 40.0);
	float swirl = 0.5 + 0.5 * sin(far * 9.0 - TIME * 0.7 + atan(spot.y, spot.x + 0.001) * 2.0);
	float glow = edge * (0.10 + 0.13 * swirl) + dot_there * step(0.35, luck) * blink * edge * 0.95;
	ALBEDO = colour * glow * amount;
	ALPHA = clamp(glow * amount, 0.0, 1.0);
}
