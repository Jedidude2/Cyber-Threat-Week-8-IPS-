shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// Birds, drawn many at a time. The mesh holds two places for each point: VERTEX for flying and CUSTOM0 for standing.
// Per bird, INSTANCE_CUSTOM is:  x  where it is in a beat of its wings, 0 to 1, or in a step when it stands (0 is standing still)
//   y  how hard it beats them, or how far it bends its head down when it stands (less than 0 is up)
//   z  how far it has folded up: 0 flying, 0.5 legs down, 1 standing      w  which way it looks, -1 to 1
// In the mesh UV2.x is 0 body, 1 wing, 2 head, 3 leg, and UV2.y how far out along the wing. UV is along and across the wing.

#include "ink.gdshaderinc"

uniform float wrist = 0.30;
uniform float shoulder = 0.046;
uniform float neck = 0.20; // how far in front of the middle the head turns
uniform float lift = 0.20; // how high the middle of the body is above the feet
uniform float amount = 0.62; // how wide the wings swing, in radians

const vec3 ink_colour = vec3(0.004, 0.005, 0.007);

varying float wing;
varying float high;

void vertex() {
	float beat = INSTANCE_CUSTOM.x * TAU;
	float hard = INSTANCE_CUSTOM.y;
	float legs = smoothstep(0.0, 0.5, INSTANCE_CUSTOM.z);
	float fold = smoothstep(0.42, 1.0, INSTANCE_CUSTOM.z);
	float nod = INSTANCE_CUSTOM.y * fold;
	float turn = INSTANCE_CUSTOM.w * 1.7;
	vec3 fly = VERTEX;
	vec3 up = NORMAL;
	wing = step(0.5, UV2.x) * step(UV2.x, 1.5);
	float head = step(1.5, UV2.x) * step(UV2.x, 2.5);
	float leg = step(2.5, UV2.x);
	float flying = hard * (1.0 - fold);
	if (wing > 0.5) {
		// up at the elbow and down at the tip when it glides, and the tip comes late in each beat
		float side = sign(fly.x);
		float a1 = 0.17 + amount * flying * sin(beat);
		float a2 = -0.10 + amount * flying * (1.25 * sin(beat - 0.95) - 0.10);
		float inner = min(UV2.y, wrist);
		float outer = max(UV2.y - wrist, 0.0);
		fly.x = side * (shoulder + inner * cos(a1) + outer * cos(a2));
		fly.y += inner * sin(a1) + outer * sin(a2);
		fly.z += outer * 0.30 * flying * max(cos(beat - 0.6), 0.0); // the tip draws in on the way up
		float a = UV2.y < wrist ? a1 : a2;
		up = vec3(-side * sin(a), cos(a), up.z);
		up = normalize(mix(up, vec3(side * 0.95, 0.30, -0.1), fold));
	}
	vec3 stand = CUSTOM0.xyz;
	if (head > 0.5) {
		vec3 pf = vec3(0.0, 0.015, -neck);
		vec3 ps = vec3(0.0, lift + neck * 0.60, -neck * 0.62);
		float c = cos(turn), s = sin(turn);
		mat3 look = mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
		float n = nod * 1.9;
		mat3 bow = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(n), -sin(n)), vec3(0.0, sin(n), cos(n)));
		fly = look * bow * (fly - pf) + pf;
		stand = look * bow * (stand - ps) + ps - vec3(0.0, nod * neck * 1.4, nod * neck * 0.9);
		up = look * bow * up;
	}
	fly.y -= 0.11 * neck * sin(beat) * flying * (1.0 - wing); // the body rises as the wings push down
	// legs come down before the wings fold
	stand.z += leg * sign(stand.x) * sin(beat) * neck * 0.13 * clamp(1.0 - stand.y / lift, 0.0, 1.0);
	vec3 down = stand - vec3(0.0, lift, 0.0);
	VERTEX = mix(leg > 0.5 ? mix(fly, down, legs) : fly, stand, fold);
	NORMAL = up;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	if (wing > 0.5) {
		if (!FRONT_FACING) { // paler underneath, dark at the tips
			c = mix(vec3(0.80, 0.80, 0.77), c, step(0.80, UV.x) * 0.75 + 0.06);
		}
		// feathers along the back edge, and the small ones in front of them
		float n = UV.x * 24.0;
		float w = clamp(fwidth(n), 0.01, 1.0);
		float line = (1.0 - smoothstep(0.10, 0.10 + w, abs(fract(n) - 0.5))) * step(0.48, UV.y) * (1.0 - smoothstep(0.35, 0.8, w));
		float row = 1.0 - smoothstep(0.012, 0.012 + fwidth(UV.y), abs(UV.y - 0.48 - 0.03 * sin(UV.x * 60.0)));
		c = mix(c, ink_colour, max(line * 0.5, row * 0.45 * (1.0 - smoothstep(0.35, 0.8, w))));
	}
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	if (wing > 0.5) { // some light comes through the feathers
		lit = max(lit, 0.45);
	}
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, high, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
