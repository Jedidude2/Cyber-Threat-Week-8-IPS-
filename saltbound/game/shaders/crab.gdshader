shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Crabs, drawn many at a time. In the mesh UV.x is the part (0 shell, 1 leg, 2 claw, 3 eye, 4 a house) and UV.y how far out along it.
// CUSTOM0 is where that part is hinged, and its place in the step.
// Per crab, COLOR is its own shade and INSTANCE_CUSTOM is:  x  how many steps it has taken    y  how big its steps are, 0 standing still
//   z  how flat it lies: 0 up on its legs, 1 tucked in      w  its claws: 1 held up at you, less than 0 picking at the sand

#include "ink.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
uniform float stride = 0.035; // metres
uniform bool forward = false; // walks the way it looks, and not sideways
uniform float spots = 1.0;

const vec3 ink_colour = vec3(0.004, 0.005, 0.007);

varying vec3 on_it;
varying float part;
varying float high;

void vertex() {
	part = UV.x;
	on_it = VERTEX;
	vec3 hinge = CUSTOM0.xyz;
	float tuck = INSTANCE_CUSTOM.z;
	float ph = (INSTANCE_CUSTOM.x + CUSTOM0.w) * TAU;
	if (part > 0.5 && part < 1.5) {
		vec3 step_by = vec3(cos(ph), max(-sin(ph), 0.0) * 0.8, 0.0) * stride * INSTANCE_CUSTOM.y * UV.y * UV.y;
		VERTEX += forward ? vec3(0.0, step_by.y, -step_by.x) : step_by;
		vec3 folded = hinge + (VERTEX - hinge) * vec3(0.62, 0.55, 0.62);
		VERTEX = mix(VERTEX, vec3(folded.x, max(folded.y - hinge.y * 0.45, 0.0), folded.z), tuck);
	} else {
		VERTEX.y += 0.10 * stride * INSTANCE_CUSTOM.y * sin(ph * 2.0) * step(part, 3.5);
		if (part > 1.5 && part < 2.5) {
			vec3 q = VERTEX - hinge;
			float up = max(INSTANCE_CUSTOM.w, 0.0);
			float pick = max(-INSTANCE_CUSTOM.w, 0.0) * max(sin(TIME * 5.0 + CUSTOM0.w * TAU + INSTANCE_CUSTOM.x * 9.0), -0.2);
			float a = up * 1.05 + pick * 0.55 - tuck * 0.25;
			q = vec3(q.x * (1.0 + up * 0.5 - pick * 0.30), q.y * cos(a) - q.z * sin(a), q.y * sin(a) + q.z * cos(a));
			q.y += max(UV.y - 1.0, 0.0) * 0.022 * (up * 1.3 + pick * step(0.0, sin(TIME * 13.0))); // the finger opens
			q *= 1.0 - tuck * 0.35;
			VERTEX = hinge + q;
		} else if (part > 2.5 && part < 3.5) { // the stalks fold down sideways
			vec3 q = VERTEX - hinge;
			float a = tuck * 1.45 * sign(hinge.x);
			VERTEX = hinge + vec3(q.x * cos(a) + q.y * sin(a), q.y * cos(a) - q.x * sin(a), q.z);
		}
		if (part < 3.5) {
			VERTEX.y -= tuck * hinge.y * 0.4 + tuck * 0.02 * step(part, 0.5);
		}
	}
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float blot = texture(strokes, on_it.xz * 5.5 + 0.3).b;
	if (part < 0.5) { // marbled on top
		c *= mix(1.0, 0.45 + 1.1 * smoothstep(0.38, 0.62, blot), spots);
		c = mix(c, ink_colour, (1.0 - smoothstep(0.0, 0.05, abs(blot - 0.5))) * 0.55 * spots);
	} else if (part < 1.5) {
		c *= 0.75 + 0.5 * step(0.5, fract(UV.y * 4.0));
	}
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, high, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
