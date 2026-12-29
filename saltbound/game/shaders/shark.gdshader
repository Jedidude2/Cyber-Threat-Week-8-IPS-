shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// Every shark. The body bends as it swims and turns, the jaw drops out from under the snout, the gums push forward, the gills
// breathe and a pale lid covers the eye as it bites. The markings are painted in the picture.
// The scripts turn the dials. In the mesh (tools/shark_kit.py) green says what each bit is: 0 skin, 0.2 inside the mouth, 0.3 tooth,
// 0.5 fin, 0.6 tail, 0.7 belly fin, 0.8 side fin, 1 eye. Red is how much the jaw carries it along, or in a fin how far it is from
// the root, where 1 is 0.4 of the shark's length. Blue is 1 on the free edge of a gill, the gums, the point of a tooth and the top
// of an eye, and in a fin it runs from the front to the back.

#include "ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float metres = 3.4; // from nose to tail
uniform float nose = -1.56; // z at the tip of the nose
uniform vec4 sway = vec4(0.010, -0.075, 0.175, 0.90); // how far it swings at the nose, two numbers that grow it to the tail, and how many waves fit along it
uniform float flutter = 0.25; // how loose the fins are
uniform vec3 shoulder = vec3(0.2, -0.1, -0.8); // where the right side fin joins on
uniform vec3 hinge = vec3(0.0, 0.0, -1.2); // the corner of the mouth
uniform vec2 opens = vec2(0.77, 0.26); // how far the jaw drops and the head lifts, in radians
uniform float tooth = 0.03; // how long the teeth are
uniform float shine : hint_range(0.0, 1.0) = 0.25; // a wet glint

uniform float swim = 0.0; // where it is in a stroke of the tail
uniform float effort = 1.0; // how wide the strokes are
uniform float gape : hint_range(0.0, 1.0) = 0.0; // how far the mouth is open
uniform float sting : hint_range(0.0, 1.0) = 0.0; // flashes when it is hit
uniform float bend = 0.0; // how it curves in a turn, plus is to its left
uniform float sweep = 0.0; // the head alone turns, in radians, plus is to its left
uniform float hunch : hint_range(0.0, 1.0) = 0.0; // the warning: snout up, back arched, side fins held down
uniform float limp : hint_range(0.0, 1.0) = 0.0; // 1 is dead

varying vec3 spot; // where this is on a shark lying still, for the pen strokes
varying vec3 facing;
varying float high;
varying vec2 what; // the kind of bit it is, and blue

vec3 nod(vec3 p, vec3 at, float a) { // turns up or down about a line across the shark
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
	float kind = COLOR.g;
	bool fin = kind > 0.35 && kind < 0.95;
	bool low = COLOR.r > 0.5;
	float live = 1.0 - limp;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	spot = p;
	facing = n;
	what = vec2(kind, COLOR.b);

	// the mouth: teeth lie back in the gums until it opens, then the jaw drops, the top gums push out and the snout lifts
	if (kind > 0.1 && kind < 0.35) {
		float shut = 1.0 - smoothstep(0.02, 0.32, gape);
		bool bite = kind > 0.25;
		if (bite) {
			p.y += (low ? -1.1 : 1.1) * COLOR.b * tooth * shut;
		}
		if (!low) {
			float out_by = (bite ? 1.0 : COLOR.b) * gape * metres;
			p.yz -= vec2(0.0075, 0.0045) * out_by;
		}
	} else if (kind < 0.05 && COLOR.b > 0.0) { // gills
		p += n * COLOR.b * metres * live * (0.0011 + 0.0016 * sin(TIME * 2.3 - spot.z * 5.0) + 0.0030 * hunch + 0.0020 * gape);
	}
	float a = !fin && COLOR.r > 0.0 ? -gape * opens.x * COLOR.r : gape * opens.y * (1.0 - smoothstep(hinge.z - 0.06 * metres, hinge.z + 0.05 * metres, p.z));
	p = nod(p, hinge, a);
	n = nod(n, vec3(0.0), a);

	// the fins are stiff, and only their ends give
	float far = COLOR.r * 0.4 * metres; // from the root of the fin
	if (fin) {
		float work = 0.3 + 0.7 * clamp(effort, 0.0, 1.6);
		if (kind > 0.75) { // side fins are wings: they tip into a turn, and drop when it means to warn you
			float side = p.x < 0.0 ? -1.0 : 1.0;
			vec3 at = vec3(shoulder.x * side, shoulder.yz);
			float down = side * (-0.62 * hunch - 0.35 * limp + 0.05 * sin(swim * 0.5 - COLOR.r * 2.0) * live) + bend * 0.16;
			float flex = side * 0.10 * COLOR.r * sin(swim - 1.2) * work * live;
			p = at + tip(p - at, down + flex);
			n = tip(n, down + flex);
		} else {
			float lag = sin(swim - 1.1 - COLOR.b * 1.5 - COLOR.r * 2.2);
			p.x += far * flutter * (lag * (kind > 0.55 ? 0.62 : 0.20) * work * live + 0.35 * limp * COLOR.r);
		}
	}

	// the head: it turns by itself, and lifts as a warning
	float e = (p.z - nose) / metres; // 0 at the nose and 1 at the tip of the tail
	float ahead = 1.0 - smoothstep(0.08, 0.26, e);
	vec3 neck = vec3(0.0, 0.0, nose + 0.20 * metres);
	p = neck + swing(p - neck, -sweep * ahead);
	n = swing(n, -sweep * ahead);
	float up = 0.30 * hunch * (1.0 - smoothstep(0.10, 0.42, e));
	neck.z = nose + 0.30 * metres;
	p = nod(p, neck, up);
	n = nod(n, vec3(0.0), up);
	p.y -= hunch * metres * 0.10 * smoothstep(0.45, 1.0, e) * smoothstep(0.45, 1.0, e);

	// the spine: a wave that runs to the tail and grows on the way, on top of the bend of a turn
	e = (p.z - nose) / metres;
	float wave = swim - sway.w * TAU * e;
	float size = (sway.x + (sway.y + sway.z * e) * e) * effort * live;
	float growing = (sway.y + 2.0 * sway.z * e) * effort * live;
	float off = size * sin(wave) * metres;
	float slope = growing * sin(wave) - size * sway.w * TAU * cos(wave);
	float turn = abs(bend) < 0.002 ? -0.002 : -bend;
	float middle = -nose / metres;
	a = turn * (e - middle);
	vec2 spine = vec2(2.0 * sin(a * 0.5) * sin(a * 0.5), sin(a)) / turn * metres; // x and z
	spine += vec2(cos(a), -sin(a)) * off;
	a += atan(slope);
	p = vec3(spine.x + p.x * cos(a), p.y, spine.y - p.x * sin(a));
	n = swing(n, a);

	VERTEX = p;
	NORMAL = n;
	high = (MODEL_MATRIX * vec4(p, 1.0)).y;
}

void fragment() {
	vec3 c = paint_in(texture(picture, UV).rgb);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (what.x < 0.05) { // pen strokes in the shade
		float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
		c *= 1.0 - 0.40 * shade * ink_hatch(spot, facing, 0.050);
	}
	if (what.x > 0.1 && what.x < 0.25) { // little light gets into a mouth
		c = mix(vec3(dot(c, vec3(0.30, 0.59, 0.11))), c, 0.45) * 0.60;
	}
	if (what.x > 0.95) { // the eye: a glint that stays with you, and a pale lid that comes up from below
		float glint = smoothstep(0.972, 0.980, dot(NORMAL, normalize(VIEW * 1.15 + vec3(-0.42, 0.62, 0.0))));
		c = mix(c, vec3(1.0), glint * (1.0 - limp));
		float lid = 1.12 * smoothstep(0.45, 0.85, gape) - 0.06;
		c = mix(c, vec3(0.004), step(what.y, lid + 0.06) * step(0.0, lid));
		c = mix(c, paint_in(vec3(0.84, 0.83, 0.77)) * (0.72 + 0.28 * step(0.10, fract(what.y * 5.0))), step(what.y, lid));
		c = mix(c, vec3(0.42, 0.46, 0.45), 0.55 * limp);
	}
	c = mix(c, vec3(dot(c, vec3(0.30, 0.59, 0.11))) * vec3(1.05, 1.02, 0.95), 0.35 * limp);
	c = mix(c, vec3(1.0, 0.30, 0.18), sting * 0.75);
	ALBEDO = paint_out(c);
	if (night.y > 0.01) { // plankton lights up along its sides as it cuts through the water
		float edge = 1.0 - abs(dot(normalize(NORMAL), VIEW));
		float streak = 0.5 + 0.5 * sin((spot.z - nose) / metres * 46.0 - swim * 2.0 + sin(spot.y * 14.0) * 1.3);
		float glow = smoothstep(0.35, 0.95, edge + 0.15 * streak) * (1.0 - smoothstep(-0.15, 0.05, high)) * min(effort, 1.4);
		EMISSION = paint_out(vec3(0.010, 0.230, 0.240) * glow * night.y);
	}
	ROUGHNESS = 1.0;
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	lit += shine * smoothstep(0.965, 0.978, dot(NORMAL, normalize(LIGHT + VIEW)));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, high, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
