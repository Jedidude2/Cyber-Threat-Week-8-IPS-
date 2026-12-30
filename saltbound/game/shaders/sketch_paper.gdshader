shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// The sheet on the drawing block, in somebody's hands.

#include "ink.gdshaderinc"
#include "sketch.gdshaderinc"

void fragment() {
	vec3 paper = vec3(0.95, 0.92, 0.83) * (0.96 + 0.06 * texture(strokes, UV * 5.0).b);
	ALBEDO = paint_out(paint_in(sketch(UV, paper)));
	ROUGHNESS = 1.0;
}

void light() {
	float lit = 0.75 + 0.25 * ink_light(dot(NORMAL, LIGHT));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(vec3(0.0, 1.0, 0.0), 20.0, LIGHT_COLOR, lit);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
