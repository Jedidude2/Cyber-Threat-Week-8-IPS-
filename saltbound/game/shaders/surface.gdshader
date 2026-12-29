shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Everything solid: timber, steel, rope, rock. The ink lines and paint are already in the texture.

#include "ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float texture_scale = 1.0;
uniform float hatching : hint_range(0.0, 1.0) = 0.5;
uniform float hatch_gap = 0.035;
uniform float shine : hint_range(0.0, 1.0) = 0.0;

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
	float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
	c *= 1.0 - 0.62 * hatching * shade * ink_hatch(spot, facing, hatch_gap);
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	if (shine > 0.0) {
		lit += shine * smoothstep(0.975, 0.985, dot(NORMAL, normalize(LIGHT + VIEW)));
	}
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, high, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
