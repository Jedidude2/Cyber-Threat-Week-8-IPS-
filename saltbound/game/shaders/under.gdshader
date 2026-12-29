shader_type canvas_item;
// Colours the edges of the picture: sea green when your eyes are under water, red when something hurts you.

uniform vec4 colour : source_color = vec4(0.01, 0.10, 0.13, 0.75);
uniform float amount = 1.0;

void fragment() {
	COLOR = vec4(colour.rgb, smoothstep(0.35, 0.85, distance(UV, vec2(0.5))) * colour.a * amount);
}
