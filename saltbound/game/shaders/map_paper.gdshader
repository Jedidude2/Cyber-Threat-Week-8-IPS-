shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled;
// A map on old paper that rolls itself up from both sides. "open" is how far it is unrolled.
// Drawn closer than it really is, like everything in your hands, so that it never pokes through a wall.

#include "ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float open : hint_range(0.0, 1.0) = 1.0;
uniform vec2 size = vec2(0.42, 0.315);
uniform float roll = 0.011; // how thick the roll is when it is shut, in metres
uniform bool held = true;

varying float curl;
varying float high;

void vertex() {
	float side = VERTEX.x < 0.0 ? -1.0 : 1.0;
	float far = abs(VERTEX.x);
	float flat_part = (size.x * 0.5 - 0.022) * open;
	float over = max(far - flat_part, 0.0);
	float r = roll + 0.010 * open;
	float angle = min(over / r, 20.0);
	r *= 1.0 - 0.018 * angle;
	vec3 p = VERTEX;
	p.x = side * (min(far, flat_part) + r * sin(angle));
	p.z += r * (1.0 - cos(angle));
	p.z += 0.0035 * open * (sin(VERTEX.x * 17.0 + 1.0) * cos(VERTEX.y * 11.0) + 0.5 * sin(VERTEX.y * 23.0 + TIME * 0.9));
	NORMAL = normalize(vec3(-side * sin(angle), 0.0, cos(angle)));
	curl = angle;
	VERTEX = p;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	if (held) {
		POSITION = PROJECTION_MATRIX * vec4((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.33, 1.0);
	}
}

void fragment() {
	vec4 ink = texture(picture, UV);
	if (ink.a < 0.5) {
		discard;
	}
	vec3 c = paint_in(ink.rgb);
	if (!FRONT_FACING) { // the back is plain
		c = vec3(0.60, 0.44, 0.24);
		c *= 1.0 - 0.18 * smoothstep(0.3, 0.7, sin(UV.x * 40.0 + sin(UV.y * 9.0) * 2.0) * 0.5 + 0.5);
	}
	c *= 1.0 - 0.32 * smoothstep(0.6, 2.4, curl);
	ALBEDO = paint_out(c);
	EMISSION = paint_out(c * 0.035); // so that you can just make it out at night
	ROUGHNESS = 1.0;
}

void light() {
	float d = abs(dot(NORMAL, LIGHT));
	float lit = 0.35 + 0.65 * smoothstep(0.0, 0.5, d);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, high, LIGHT_COLOR, lit * mix(0.45, 1.0, smoothstep(0.25, 0.6, ATTENUATION)));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
