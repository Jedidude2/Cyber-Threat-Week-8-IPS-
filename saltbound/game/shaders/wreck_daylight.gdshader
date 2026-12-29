shader_type spatial;
render_mode unshaded, ambient_light_disabled, shadows_disabled;
// Portholes from inside: grimy glass with the day behind it, and green water where they are under.

#include "wreck.gdshaderinc"

uniform sampler2D steel : filter_linear_mipmap_anisotropic, repeat_enable;

void vertex() {
	WRECK_VERTEX
}

void fragment() {
	float r = length(UV);
	float grime = texture(steel, UV * 0.21 + spot.xz * 0.37).g;
	float dirt = smoothstep(0.35, 0.95, r + (0.6 - grime) * 0.9);
	float wave = 0.03 * sin(UV.x * 5.0 + TIME * 1.3) + 0.02 * sin(UV.x * 11.0 - TIME * 1.9);
	float under = smoothstep(0.02, -0.02, spot.y + wave);
	vec3 day = max(ink_air(vec3(0.0, 1.0, 0.0), 1.0) * 2.3, vec3(0.0));
	vec3 sea = vec3(0.030, 0.300, 0.330) * mix(1.0, 0.6, smoothstep(0.0, 2.0, -spot.y));
	vec3 c = mix(day, sea, under);
	c = mix(c, c * vec3(0.30, 0.24, 0.15), dirt);
	c = mix(c, vec3(0.012), smoothstep(0.90, 0.99, r));
	ALBEDO = paint_out(c);
}
