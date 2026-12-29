shader_type canvas_item;
// The dark that closes in from the edges when you run out of air. Its rim is brushed on with ink, and it beats with your heart.

uniform float amount : hint_range(0.0, 1.0) = 0.0; // 1 leaves only a small hole in the middle
uniform float beat : hint_range(0.0, 1.0) = 0.0;
uniform float wide = 1.78; // the shape of the screen, width by height
uniform vec4 colour : source_color = vec4(0.008, 0.030, 0.050, 1.0);

void fragment() {
	vec2 p = (UV - 0.5) * vec2(mix(1.0, wide, 0.72), 1.0);
	float a = atan(p.y, p.x);
	float r = length(p);
	float t = TIME;
	float rag = 0.022 * sin(a * 9.0 + t * 0.7) + 0.016 * sin(a * 23.0 - t * 1.1) + 0.010 * sin(a * 61.0 + t * 0.5);
	float hole = mix(1.02, 0.17, pow(amount, 0.8)) - 0.055 * beat * amount + rag;
	float dark = smoothstep(hole, hole + 0.05, r) * 0.42 + smoothstep(hole + 0.10, hole + 0.16, r) * 0.30 + smoothstep(hole + 0.20, hole + 0.34, r) * 0.28;
	// strokes of the pen that run in towards the middle
	float line = abs(fract(a * 28.65 + 0.25 * sin(r * 30.0)) - 0.5) * 2.0;
	float stroke = smoothstep(0.62, 0.74, line) * smoothstep(hole - 0.10, hole + 0.02, r + 0.06 * sin(a * 47.0)) * (1.0 - smoothstep(hole + 0.05, hole + 0.16, r));
	COLOR = vec4(colour.rgb, max(dark, stroke * 0.55) * smoothstep(0.0, 0.10, amount));
}
