shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Brass, bronze, steel and gold. The same paint as everything else, with the ground, the horizon and the sky lying on it in
// hard bands that slide as it turns. "gleam" says how polished it is: 0 is plain paint.

#include "ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float texture_scale = 1.0;
uniform float hatching : hint_range(0.0, 1.0) = 0.35;
uniform float hatch_gap = 0.012;
uniform float gleam : hint_range(0.0, 1.0) = 0.6;

varying vec3 spot;
varying vec3 facing;
varying float high;

void vertex() {
	spot = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	facing = NORMAL;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 c = paint_in(texture(picture, UV * texture_scale).rgb) * paint_in(tint.rgb) * COLOR.rgb;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-v, n);
	float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
	c *= 1.0 - 0.62 * hatching * shade * ink_hatch(spot, facing, hatch_gap);
	float bands = 0.52 + 0.88 * smoothstep(-0.05, 0.01, r.y) - 0.50 * smoothstep(0.20, 0.25, r.y) + 0.34 * smoothstep(0.58, 0.63, r.y);
	c *= mix(1.0, bands, gleam);
	c = mix(c, vec3(1.0, 0.93, 0.74) * 1.25, gleam * smoothstep(0.955, 0.965, dot(r, sun_direction)));
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	lit += gleam * 0.8 * smoothstep(0.965, 0.978, dot(NORMAL, normalize(LIGHT + VIEW)));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, high, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
