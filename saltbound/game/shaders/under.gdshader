shader_type canvas_item;
// Darkens the edges of the picture when your eyes are under water.

void fragment() {
	float d = distance(UV, vec2(0.5));
	COLOR = vec4(0.01, 0.10, 0.13, smoothstep(0.35, 0.85, d) * 0.75);
}
