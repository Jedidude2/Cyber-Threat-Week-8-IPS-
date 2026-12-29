shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// The big windows of the bridge: grimy, cracked, and still in one piece.

#include "wreck.gdshaderinc"

uniform sampler2D steel : filter_linear_mipmap_anisotropic, repeat_enable;

void vertex() {
	WRECK_VERTEX
}

void fragment() {
	vec2 side = wreck_side(spot, way);
	float grime = texture(steel, side / 2.3).g;
	float w = clamp(fwidth(grime), 0.02, 0.3);
	float dirt = 1.0 - smoothstep(0.30 - w, 0.30 + w, grime);
	float slant = fract(side.x * 0.55 + side.y * 0.75);
	float s = clamp(fwidth(slant), 0.01, 0.3);
	float band = smoothstep(0.60 - s, 0.60 + s, slant) * (1.0 - smoothstep(0.74 - s, 0.74 + s, slant)) + smoothstep(0.80 - s, 0.80 + s, slant) * (1.0 - smoothstep(0.84, 0.84 + s, slant));
	vec3 c = mix(vec3(0.60, 0.74, 0.74), vec3(0.30, 0.26, 0.17), dirt);
	ALBEDO = paint_out(c);
	ALPHA = mix(0.10, 0.62, dirt) + 0.20 * band * (1.0 - dirt);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += wreck_day(vec3(0.0, 1.0, 0.0), 0.5);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, 0.6 * ATTENUATION);
	}
}
