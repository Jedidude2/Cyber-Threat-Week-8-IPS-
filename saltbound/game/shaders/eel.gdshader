shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// A moray in its hole. The hole is at the origin and looks out along -z. The body runs along a curve from there to wherever the
// head is, so it can sway, follow you with its face and strike. What is still in the hole is squeezed thin, so that it never
// pokes out of the rock. The mesh lies straight with its nose to -z, see tools/make_dangers.py and tools/fish_kit.py.

#include "ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float metres = 1.8;
uniform float nose = -0.9;
uniform vec3 hinge = vec3(0.0, 0.0, -0.8); // the corner of the mouth
uniform vec2 opens = vec2(0.66, 0.2);
uniform float shine : hint_range(0.0, 1.0) = 0.3;
uniform float deep = 0.34; // how much room there is in the hole

instance uniform vec3 head = vec3(0.0, 0.05, -0.42); // where the nose is
instance uniform vec3 facing = vec3(0.0, 0.0, -1.0); // which way it looks
instance uniform vec4 dials = vec4(0.2, 0.45, 0.0, 0.0); // mouth open, how much of it is out of the hole, limp, flash when it is hurt

varying vec3 spot;
varying vec3 flat_normal;
varying float high;
varying float what;

vec3 nod(vec3 p, vec3 at, float a) {
	vec2 r = p.yz - at.yz;
	return vec3(p.x, at.y + r.x * cos(a) - r.y * sin(a), at.z + r.x * sin(a) + r.y * cos(a));
}

void vertex() {
	float kind = COLOR.g;
	bool fin = kind > 0.35 && kind < 0.95;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	spot = p;
	flat_normal = n;
	what = kind;
	float live = 1.0 - dials.z;
	float s = p.z - nose; // from the nose back
	float a = !fin && COLOR.r > 0.0 ? -dials.x * opens.x * COLOR.r : dials.x * opens.y * (1.0 - smoothstep(hinge.z - 0.05 * metres, hinge.z, p.z));
	p = nod(p, hinge, a);
	n = nod(n, vec3(0.0), a);
	float puff = smoothstep(0.035, 0.075, s / metres) * (1.0 - smoothstep(0.10, 0.16, s / metres)); // the throat pumps water over the gills
	p.xy *= 1.0 + puff * live * (0.05 + 0.06 * sin(TIME * 1.9 + 1.2));
	if (fin) {
		p.x += COLOR.r * 0.4 * metres * 0.10 * sin(TIME * 2.6 - s * 14.0) * live;
	}

	float reach = max(dials.y, 0.05);
	float along = reach - (p.z - nose); // from the hole, the way the body runs
	float t = along / reach;
	vec3 way = vec3(0.0, 0.0, -1.0);
	vec3 at;
	if (t > 0.0) {
		vec3 one = way * reach * 0.42;
		vec3 two = head - facing * reach * 0.36;
		float u = 1.0 - t;
		at = 3.0 * u * u * t * one + 3.0 * u * t * t * two + t * t * t * head;
		way = normalize(3.0 * u * u * one + 6.0 * u * t * (two - one) + 3.0 * t * t * (head - two) + vec3(0.0, 0.0, -0.0001));
	} else {
		at = vec3(0.0, 0.0, min(-along, deep));
		p.xy *= mix(1.0, 0.12, smoothstep(0.05, deep, -along)); // out of sight
	}
	vec3 right = normalize(cross(way, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(right, way);
	float loose = clamp(t, 0.0, 1.0) * (1.0 - clamp(t, 0.0, 1.0)) * 4.0 * live;
	at += right * loose * 0.035 * sin(TIME * 1.1 - t * 3.2) + up * loose * 0.014 * sin(TIME * 0.8 + 1.0);
	VERTEX = at + right * p.x + up * p.y;
	NORMAL = right * n.x + up * n.y - way * n.z;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 c = paint_in(texture(picture, UV).rgb);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (what < 0.1) {
		float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
		c *= 1.0 - 0.40 * shade * ink_hatch(spot, flat_normal, 0.022);
	}
	if (what > 0.95) {
		c = mix(c, vec3(1.0), smoothstep(0.972, 0.980, dot(NORMAL, normalize(VIEW * 1.15 + vec3(-0.42, 0.62, 0.0)))) * (1.0 - dials.z));
	}
	c = mix(c, vec3(dot(c, vec3(0.30, 0.59, 0.11))), 0.35 * dials.z);
	c = mix(c, vec3(1.0, 0.30, 0.18), dials.w * 0.7);
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
}

void light() {
	float toward = dot(NORMAL, LIGHT);
	if (what > 0.45 && what < 0.95) {
		toward = max(toward, -toward * 0.85); // light comes through a fin
	}
	float lit = ink_light(toward) + shine * smoothstep(0.970, 0.980, dot(NORMAL, normalize(LIGHT + VIEW)));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, high, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
