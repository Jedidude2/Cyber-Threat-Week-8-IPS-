shader_type sky;
// The painted sky. The picture covers the top half: the horizon is its bottom edge.

#include "colour.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_enable;
uniform float turn = 0.0; // spins the sky, 1.0 is once round
uniform float brightness = 1.0;
uniform float saturation = 1.35;
uniform float contrast = 1.10;
uniform vec3 below : source_color = vec3(0.10, 0.25, 0.29);

void sky() {
	vec3 d = normalize(EYEDIR);
	float u = atan(d.x, -d.z) / TAU + turn;
	float v = 1.0 - asin(clamp(d.y, 0.0, 1.0)) / (PI * 0.5);
	float soft = AT_CUBEMAP_PASS ? 3.0 : 0.0;
	vec3 c = paint_in(textureLod(picture, vec2(u, clamp(v, 0.002, 0.996)), soft).rgb) * brightness;
	c = mix(vec3(dot(c, vec3(0.30, 0.59, 0.11))), c, saturation);
	c = max(mix(vec3(0.42), c, contrast), vec3(0.0));
	COLOR = paint_out(mix(c, paint_in(below), (1.0 - smoothstep(-0.25, 0.0, d.y))));
}
