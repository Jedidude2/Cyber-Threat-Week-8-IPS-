shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// Lizards, drawn many at a time. In the mesh UV.x is the part (0 body, 1 leg, 2 eye, 3 tongue) and UV.y how far along or out it is.
// Per lizard COLOR is its shade (alpha: 0 a striped skink, 1 a spotted monitor) and INSTANCE_CUSTOM is:
//   x  how far it is in a step    y  how fast it goes, 0 to 1    z  how high it holds its head    w  how far its tongue is out

#include "ink.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;

const vec3 ink_colour = vec3(0.004, 0.005, 0.007);

varying vec3 on_it;
varying float part;
varying float high;
varying vec4 own;

void vertex() {
	part = UV.x;
	on_it = VERTEX;
	own = COLOR;
	float ph = INSTANCE_CUSTOM.x * TAU;
	float go = INSTANCE_CUSTOM.y;
	vec3 hinge = CUSTOM0.xyz;
	float z = part > 0.5 && part < 1.5 ? hinge.z : VERTEX.z;
	if (part > 0.5 && part < 1.5) {
		float a = ph + CUSTOM0.w * TAU;
		VERTEX.z -= cos(a) * 0.042 * go * UV.y;
		VERTEX.y += max(-sin(a), 0.0) * 0.022 * go * UV.y;
	}
	// it swims over the ground, and the tail follows
	float loose = 0.35 + 1.6 * smoothstep(0.1, 0.7, z) + 0.5 * smoothstep(-0.1, -0.3, z);
	VERTEX.x += sin(ph - z * 7.0) * 0.034 * go * loose + 0.05 * (1.0 - go) * sin(z * 4.0 + MODEL_MATRIX[3].x * 3.0) * smoothstep(0.1, 0.7, z);
	// head up on its front legs
	float front = smoothstep(0.10, -0.12, VERTEX.z);
	if (part < 0.5 || part > 1.5) {
		VERTEX.y += front * INSTANCE_CUSTOM.z * 0.045 + smoothstep(-0.12, -0.30, VERTEX.z) * INSTANCE_CUSTOM.z * 0.035;
	}
	if (part > 2.5) {
		VERTEX.z += (1.0 - INSTANCE_CUSTOM.w) * 0.09;
	}
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	if (part < 1.5) {
		float up = smoothstep(-0.1, 0.4, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
		float blot = texture(strokes, on_it.xz * vec2(3.0, 1.6)).b;
		float side = abs(on_it.x) / max(0.05 - 0.05 * smoothstep(0.1, 0.7, on_it.z), 0.006);
		vec3 skink = mix(c * 0.55, c * 2.1, smoothstep(0.42, 0.50, side) * smoothstep(0.80, 0.72, side));
		skink = mix(skink, c * vec3(0.7, 1.0, 1.5), smoothstep(0.25, 0.55, on_it.z) * 0.8);
		float rows = abs(fract(on_it.z * 11.0 + blot * 0.5) - 0.5);
		vec3 big = mix(c * 0.32, c * vec3(1.9, 1.6, 0.8), step(rows, 0.16) * step(0.34, fract(on_it.x * 34.0 + floor(on_it.z * 11.0) * 0.5)) + step(rows, 0.12) * step(0.15, on_it.z));
		c = mix(skink, big, step(0.5, own.a));
		c *= 0.75 + 0.5 * step(0.5, blot);
		c = mix(c, c * 1.6, 1.0 - up);
	}
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, high, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
