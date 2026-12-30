// Turns a picture of the real view into a drawing: pen lines where it changes, hatching where it is dark, and a thin wash of
// colour at the end. "drawn" says how far it has got, and it goes over the paper the way a hand does.

uniform sampler2D view : filter_linear, repeat_disable; // as it looks on a screen, so without source_color
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
uniform float drawn : hint_range(0.0, 1.0) = 0.0;

float sketch_grey(vec2 uv) {
	return dot(texture(view, uv).rgb, vec3(0.30, 0.55, 0.15));
}

// "uv" runs from the left and from the top.
vec3 sketch(vec2 uv, vec3 paper) {
	vec2 px = vec2(1.0 / 512.0, 1.0 / 384.0);
	float noise = texture(strokes, uv * 1.7).b;
	vec2 at = uv + (vec2(noise, texture(strokes, uv.yx * 1.9).b) - 0.5) * 0.010; // a hand is never quite steady
	float a = sketch_grey(at + vec2(-px.x, -px.y) * 1.3);
	float b = sketch_grey(at + vec2(px.x, -px.y) * 1.3);
	float c = sketch_grey(at + vec2(-px.x, px.y) * 1.3);
	float d = sketch_grey(at + vec2(px.x, px.y) * 1.3);
	float edge = smoothstep(0.045, 0.16, abs(a - d) + abs(b - c));
	float mid = (a + b + c + d) * 0.25;
	vec2 q = uv * vec2(4.0, 3.0);
	float one = abs(fract((q.x + q.y) * 17.0 + noise * 0.8) - 0.5) * 2.0;
	float two = abs(fract((q.x - q.y) * 15.0 + noise * 0.8) - 0.5) * 2.0;
	float hatch = smoothstep(0.42, 0.10, mid) * smoothstep(0.55, 0.85, one);
	hatch = max(hatch, smoothstep(0.22, 0.04, mid) * smoothstep(0.55, 0.85, two));

	// outlines first, from left to right, then the shade, then the wash
	float order = uv.x * 0.62 + uv.y * 0.22 + noise * 0.30;
	float lines = smoothstep(order - 0.02, order + 0.02, drawn * 1.9);
	float shade = smoothstep(order - 0.02, order + 0.02, (drawn - 0.38) * 2.2);
	float wash = smoothstep(order - 0.25, order + 0.10, (drawn - 0.70) * 4.4);
	vec3 colour = texture(view, uv + (noise - 0.5) * 0.02).rgb;
	vec3 sheet = mix(paper, paper * mix(vec3(0.94), clamp(colour * 1.25 + 0.12, vec3(0.0), vec3(1.0)), 0.62), wash);
	vec3 pen = vec3(0.10, 0.09, 0.12);
	sheet = mix(sheet, pen, edge * lines * 0.88);
	return mix(sheet, pen, hatch * shade * 0.55);
}
