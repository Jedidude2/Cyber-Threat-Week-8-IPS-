// Everything that swims. The body bends down its spine, fins flutter, side fins paddle and the mouth opens.
// The markings are painted in the picture. fish.gdshader is for the world, for one fish or for many copies at once,
// and fish_held.gdshader is for a fish in your hands.
//
// In the mesh (tools/fish_kit.py) green says what each bit is: 0 skin, 0.2 inside the mouth, 0.3 tooth, 0.4 spine, 0.5 fin,
// 0.6 tail, 0.7 belly fin, 0.8 side fin, 1 eye. Red is how much the jaw carries it along. In a fin red is how far it is
// from the root, where 1 is 0.4 of the fish's length, and blue runs from the front of the fin to the back.

#include "ink.gdshaderinc"
#ifndef HELD
#include "bend.gdshaderinc"
#include "caustics.gdshaderinc"
varying vec3 place; // where this is in the world
varying float net; // the moving light that waves throw on its back
#endif

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float metres = 0.5; // from nose to tail
uniform vec4 sway = vec4(0.012, -0.060, 0.130, 0.95); // how far it swings at the nose, two numbers that grow it to the tail, and how many waves fit along it
uniform float flutter = 1.0; // how loose the fins are
uniform float paddle = 0.0; // how much it rows with its side fins
uniform vec3 shoulder = vec3(0.05, 0.0, -0.1); // where the right side fin joins on
uniform vec3 hinge = vec3(0.0, 0.0, -0.2); // the corner of the mouth
uniform vec2 opens = vec2(0.6, 0.14); // how far the jaw drops and the head lifts, in radians
uniform vec2 wing = vec2(0.0); // for rays: how steeply the edges flap, and how many waves run along them
uniform float shine : hint_range(0.0, 1.0) = 0.35; // a wet glint
uniform float silver : hint_range(0.0, 1.0) = 0.0; // a bright side that flashes as it turns

// The dials. LiveFish turns them for one fish. When many are drawn at once INSTANCE_CUSTOM holds the first three, and 1 in the last place.
instance uniform vec4 motion = vec4(0.0, 0.4, 0.0, 0.0); // place in a stroke of the tail, how hard it swims, how it bends (left is plus), how it thrashes
instance uniform vec4 dials = vec4(0.0, 1.0, 0.0, 0.0); // mouth open, side fins out, limp (1 is dead), flash when it is hurt

varying vec3 spot; // where this is on a fish lying still, for the pen strokes
varying vec3 facing;
varying float high;
varying vec2 what; // the kind of bit it is, and how limp

vec3 nod(vec3 p, vec3 at, float a) { // turns up or down about a line across the fish
	vec2 r = p.yz - at.yz;
	return vec3(p.x, at.y + r.x * cos(a) - r.y * sin(a), at.z + r.x * sin(a) + r.y * cos(a));
}

vec3 swing(vec3 r, float a) { // turns about a line straight up
	return vec3(r.x * cos(a) + r.z * sin(a), r.y, r.z * cos(a) - r.x * sin(a));
}

vec3 tip(vec3 r, float a) { // turns about a line from nose to tail
	return vec3(r.x * cos(a) - r.y * sin(a), r.x * sin(a) + r.y * cos(a), r.z);
}

void vertex() {
	vec4 m = motion;
	vec4 d = dials;
	if (INSTANCE_CUSTOM.a > 0.5) { // one of many
		m = vec4(INSTANCE_CUSTOM.rgb, 0.0);
		d = vec4(0.0, 1.0, 0.0, 0.0);
	}
	float kind = COLOR.g;
	bool fin = kind > 0.35 && kind < 0.95;
	float live = 1.0 - d.z;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	spot = p;
	facing = n;
	what = vec2(kind, d.z);

	// the mouth: the jaw drops and the head lifts a little
	if (d.x > 0.0) {
		float a = !fin && COLOR.r > 0.0 ? -d.x * opens.x * COLOR.r : d.x * opens.y * (1.0 - smoothstep(hinge.z - metres * 0.05, hinge.z, p.z));
		p = nod(p, hinge, a);
		n = nod(n, vec3(0.0), a);
	}

	// the fins
	float far = COLOR.r * 0.4 * metres; // from the root of the fin
	if (fin) {
		float work = 0.35 + 0.65 * clamp(m.y, 0.0, 1.5);
		if (kind > 0.75) { // side fins row, and lie back against the body at speed
			float side = p.x < 0.0 ? -1.0 : 1.0;
			vec3 at = vec3(shoulder.x * side, shoulder.yz);
			float beat = m.x - COLOR.r * 1.6;
			float hard = live * (0.10 * flutter + 0.75 * paddle * (1.0 - 0.7 * smoothstep(0.5, 1.1, m.y)));
			float back = (1.0 - d.y) * 0.75 + 0.25 * d.z;
			float across = side * (hard * 0.7 * sin(beat) - back);
			float lift = side * (hard * cos(beat) - 0.35 * d.z);
			p = at + tip(swing(p - at, across), lift);
			n = tip(swing(n, across), lift);
		} else if (kind > 0.65) { // belly fins
			p += n * far * live * 0.13 * flutter * sin(m.x - COLOR.r * 3.0 + 1.0);
		} else { // back, belly and tail: a ripple from front to back
			float ripple = sin(m.x * (kind > 0.45 ? 1.0 : 0.5) - COLOR.b * 4.5 - COLOR.r * 2.4) * (kind > 0.45 ? 0.17 : 0.05);
			p.x += far * flutter * (ripple * work * live + 0.25 * d.z * COLOR.r);
		}
	}

	// rays fly with the edges of the body
	p.y += abs(p.x) * wing.x * live * (0.4 + 0.6 * m.y) * sin(m.x - wing.y * TAU * (p.z / metres + 0.5) - abs(p.x) / metres * 2.5);

	// the spine: a wave that runs to the tail and grows on the way, on top of the bend of a turn
	float e = p.z / metres + 0.5;
	float wave = m.x - sway.w * TAU * e;
	float size = (sway.x + (sway.y + sway.z * e) * e) * m.y;
	float growing = (sway.y + 2.0 * sway.z * e) * m.y;
	float off = size * sin(wave) * metres;
	float slope = growing * sin(wave) - size * sway.w * TAU * cos(wave);
	float bend = -m.z - m.w * 1.6 * sin(m.x);
	bend = abs(bend) < 0.002 ? 0.002 : bend;
	float a = bend * (e - 0.42);
	vec2 spine = vec2(2.0 * sin(a * 0.5) * sin(a * 0.5), sin(a)) / bend * metres; // x and z
	spine += vec2(cos(a), -sin(a)) * off;
	a += atan(slope);
	p = vec3(spine.x + p.x * cos(a), p.y, spine.y - p.x * sin(a) - 0.08 * metres);
	n = swing(n, a);
	high = (MODEL_MATRIX * vec4(p, 1.0)).y;
#ifndef HELD
	place = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
#endif

#ifndef HELD
	if (PROJECTION_MATRIX[3][3] < 0.5) { // but its shadow falls from where it is
		p = bend_light(p, MODEL_MATRIX, CAMERA_POSITION_WORLD); // from over the water it looks less deep than it is
	}
#endif

	VERTEX = p;
	NORMAL = n;
#ifdef HELD
	// Drawn at a third of the distance and a third of the size, which looks the same but never pokes through a wall.
	POSITION = PROJECTION_MATRIX * vec4((MODELVIEW_MATRIX * vec4(p, 1.0)).xyz * 0.33, 1.0);
#endif
}

void fragment() {
	vec3 c = paint_in(texture(picture, UV).rgb);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	bool skin = what.x < 0.1;
	if (skin) { // pen strokes in the shade
		float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
		c *= 1.0 - 0.45 * shade * ink_hatch(spot, facing, max(metres * 0.026, 0.004));
	}
	c = mix(c, vec3(dot(c, vec3(0.30, 0.59, 0.11))) * vec3(1.05, 1.02, 0.95), 0.38 * what.y); // colour drains out of a dead one
	if (what.x > 0.95) { // the eye: a glint that stays with you, until it clouds over
		float glint = smoothstep(0.978, 0.984, dot(NORMAL, normalize(VIEW * 1.15 + vec3(-0.42, 0.62, 0.0))));
		c = mix(c, vec3(1.0), glint * (1.0 - what.y));
		c = mix(c, vec3(0.42, 0.46, 0.45), 0.55 * what.y);
	}
#ifndef HELD
	c *= water_tint(place.y);
	net = sea_net(place, n);
#endif
	c = mix(c, vec3(1.0, 0.30, 0.18), dials.w * 0.7);
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
}

#ifdef HELD
#include "held_light.gdshaderinc"
#endif

void light() {
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	float facing_it = dot(NORMAL, LIGHT);
#ifndef HELD
	if (LIGHT_IS_DIRECTIONAL && place.y < 0.0) {
		facing_it = dot(n, sea_bend(mat3(INV_VIEW_MATRIX) * LIGHT));
	}
#endif
	bool fin = what.x > 0.45 && what.x < 0.95;
	if (fin) {
		facing_it = max(facing_it, -facing_it * 0.85); // light comes through a fin
	}
	float lit = ink_light(facing_it);
	if (!fin) {
		float wet = dot(NORMAL, normalize(LIGHT + VIEW));
		lit += shine * smoothstep(0.972, 0.982, wet) + silver * 0.45 * smoothstep(0.83, 0.86, wet);
	}
	if (LIGHT_IS_DIRECTIONAL) {
		float sun = lit * smoothstep(0.25, 0.6, ATTENUATION);
#ifdef HELD
		DIFFUSE_LIGHT += held_day(n, high, LIGHT_COLOR, sun);
#else
		DIFFUSE_LIGHT += sea_day(n, place.y, LIGHT_COLOR, sun, net);
#endif
	} else {
#ifdef HELD
		DIFFUSE_LIGHT += held_lamp(n, high, LIGHT_COLOR, lit * ATTENUATION);
#else
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
#endif
	}
}
