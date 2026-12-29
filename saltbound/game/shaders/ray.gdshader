shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// A stingray. Waves run back along the edges of its disc when it swims, it can lie under a thin cover of sand with its eyes out,
// and its tail can come up over its back like a scorpion's. In the mesh (tools/make_dangers.py) green is 0 on the back, 0.1 below,
// 0.15 at the eyes, 0.2 the little fins behind, 0.4 a sting and 0.5 the tail. Red is how far out a place is, 1 at the widest,
// and blue runs along the tail.

#include "ink.gdshaderinc"
#include "caustics.gdshaderinc"
#include "sea_sand.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
uniform float metres = 1.8;
uniform float shine : hint_range(0.0, 1.0) = 0.25;
uniform float root = 0.377; // z where the tail starts
uniform float tail = 1.0; // how long it is
uniform float snout = -0.423;

instance uniform vec4 motion = vec4(0.0, 0.0, 0.0, 0.0); // place in a beat of the wings, how hard it swims, how it bends (left is plus), tail up
instance uniform vec4 dials = vec4(0.0, 0.0, 0.0, 0.0); // covered in sand, limp, flash when it is hurt, how much the edges curl up

varying vec3 spot;
varying vec3 flat_normal;
varying vec3 place; // in the world
varying float what;
varying float out_there;

void vertex() {
	float kind = COLOR.g;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	spot = p;
	flat_normal = n;
	what = kind;
	out_there = COLOR.r;
	float live = 1.0 - dials.y;
	float side = p.x < 0.0 ? -1.0 : 1.0;
	if (kind < 0.3) { // the disc
		float far = pow(max(COLOR.r, 0.0001), 1.35);
		float back = (p.z - snout) / 0.8;
		float wave = motion.x - back * 6.6 - COLOR.r * 0.9;
		float size = 0.115 * motion.y * live * (0.45 + 0.75 * back);
		float slope = size * 1.35 * sin(wave);
		p.y += far * size * sin(wave) + far * 0.05 * dials.w - far * 0.07 * dials.y;
		p.x -= side * far * 0.035 * motion.y * (0.5 + 0.5 * sin(wave));
		n = normalize(n + vec3(-side * slope * 1.6 * COLOR.r, 0.0, size * far * 6.0 * cos(wave)));
		p.x += -motion.z * 0.10 * smoothstep(0.0, 1.0, back) * back;
	} else { // the tail. It trails, or curls up and over
		float t = COLOR.b;
		float from = p.z - (root + t * tail);
		float curl = motion.w * 2.65 * live;
		float swing = -motion.z * 0.75 + 0.10 * sin(motion.x * 0.5 - t * 3.0) * (0.25 + motion.y) * live;
		float a = curl * t;
		float k = max(curl, 0.001);
		vec2 path = vec2((1.0 - cos(a)) / k, sin(a) / k) * tail; // y and z
		float y = p.y - 0.012;
		vec3 q = vec3(p.x, 0.012 + path.x + y * cos(a) + from * sin(a), root + path.y + from * cos(a) - y * sin(a));
		n = vec3(n.x, n.y * cos(a) + n.z * sin(a), n.z * cos(a) - n.y * sin(a));
		float b = swing * t;
		vec2 r = vec2(q.x, q.z - root);
		q.x = r.x * cos(b) + r.y * sin(b) - motion.z * 0.10;
		q.z = root + r.y * cos(b) - r.x * sin(b);
		p = q;
		p.y -= dials.y * t * t * 0.25;
	}
	VERTEX = p;
	NORMAL = n;
	place = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	vec3 c = paint_in(texture(picture, UV).rgb);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (what < 0.12) {
		float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
		c *= 1.0 - 0.35 * shade * ink_hatch(spot, flat_normal, 0.018);
	}
	if (dials.x > 0.0 && (what < 0.12 || what > 0.17)) { // the same sand it lies in
		vec2 tilt;
		vec3 s = sea_sand(place.xz, sand, strokes, 1.0, tilt) * water_tint(place.y);
		float lumps = 0.5 + 0.20 * sin(spot.x * 41.0 + 2.0 * sin(spot.z * 23.0)) + 0.18 * sin(spot.z * 37.0 + 1.7 * sin(spot.x * 29.0)) + 0.12 * sin((spot.x + spot.z) * 83.0);
		float thin = what > 0.17 ? 0.05 : 0.34 * exp(-pow(max(length(vec2(abs(spot.x) - 0.056, (spot.z - snout - 0.150) * 0.8)), 0.0) / 0.045, 2.0)) + 0.10 * (1.0 - out_there);
		float over = smoothstep(-0.03, 0.03, dials.x * 1.32 - thin * 1.6 - (1.0 - lumps) * 0.62 - 0.02);
		c = mix(c, s, over);
	}
	if (what > 0.14 && what < 0.16) {
		c = mix(c, vec3(1.0), smoothstep(0.972, 0.980, dot(NORMAL, normalize(VIEW * 1.15 + vec3(-0.42, 0.62, 0.0)))) * (1.0 - dials.y));
	}
	c = mix(c, vec3(dot(c, vec3(0.30, 0.59, 0.11))), 0.35 * dials.y);
	c = mix(c, vec3(1.0, 0.30, 0.18), dials.z * 0.7);
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT)) + shine * (1.0 - dials.x) * smoothstep(0.972, 0.982, dot(NORMAL, normalize(LIGHT + VIEW)));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, place.y, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
