shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// The shark. The body bends as it swims, the jaw drops, and the markings are drawn here. scripts/shark.gd turns the dials.
// In the mesh (tools/make_things.py): red moves with the jaw, green is 0 skin, 0.5 fin, 1 tooth, blue is 0.3 inside the jaw,
// 0.6 for the point of a tooth and 1 for an eye.
// u runs from nose to tail. v goes belly 0, back 1, belly 2.

#include "ink.gdshaderinc"

uniform sampler2D scars : source_color, filter_linear_mipmap, repeat_enable;
uniform float swim = 0.0; // where it is in a stroke of the tail
uniform float effort = 1.0; // how wide the strokes are
uniform float gape : hint_range(0.0, 1.0) = 0.0; // how far the mouth is open
uniform float sting : hint_range(0.0, 1.0) = 0.0; // flashes when it is hit
uniform vec3 back : source_color = vec3(0.23, 0.33, 0.38);
uniform vec3 belly : source_color = vec3(0.86, 0.87, 0.80);
uniform vec3 mouth : source_color = vec3(0.48, 0.07, 0.07);

const vec3 ink_colour = vec3(0.003, 0.004, 0.006);
const vec3 hinge = vec3(0.0, 0.02, -1.0);

varying vec3 part;
varying float high;

vec3 open_wide(vec3 p, float a) {
	vec2 r = p.yz - hinge.yz;
	return vec3(p.x, hinge.y + r.x * cos(a) - r.y * sin(a), hinge.z + r.x * sin(a) + r.y * cos(a));
}

void vertex() {
	part = COLOR.rgb;
	vec3 p = VERTEX;
	if (part.r > 0.5) {
		p = open_wide(p, -gape * 0.62);
		NORMAL = open_wide(NORMAL + hinge, -gape * 0.62) - hinge;
	} else if (p.z < hinge.z) { // the snout lifts as the jaw drops
		if (part.g > 0.75) { // the top teeth pull in as the mouth shuts, or they would poke out under the jaw
			p.y += part.b / 0.6 * 0.047 * (1.0 - smoothstep(0.0, 0.35, gape));
		}
		float a = gape * 0.20 * smoothstep(hinge.z, hinge.z - 0.25, p.z);
		p = open_wide(p, a);
	}
	float s = smoothstep(-1.3, 1.8, p.z);
	p.x += (sin(swim - p.z * 1.7) * 0.30 * s * s + sin(swim + 1.2) * 0.022) * effort;
	VERTEX = p;
	high = (MODEL_MATRIX * vec4(p, 1.0)).y;
}

void fragment() {
	float v = 1.0 - UV.y; // models have this turned over when they are brought in
	float up = 1.0 - abs(v - 1.0); // 0 belly, 1 back
	float along = UV.x;
	float worn = texture(scars, vec2(along * 1.6, v * 0.5)).r;
	float wob = 0.030 * sin(along * 31.0) + 0.020 * sin(along * 83.0 + 1.0);
	float edge = 0.44 + 0.06 * sin(along * 6.0) + wob - 0.10 * smoothstep(0.10, 0.0, along);
	vec3 top = paint_in(back) * mix(0.75, 1.12, worn);
	vec3 low = paint_in(belly) * mix(0.80, 1.05, worn);
	vec3 c = mix(low, top, smoothstep(edge - 0.008, edge + 0.008, up));
	c = mix(c, ink_colour, (1.0 - smoothstep(0.006, 0.014, abs(up - edge))) * 0.85);
	c = mix(c, top * 0.62, smoothstep(0.80, 0.83, up + wob)); // darker down the spine
	// gills
	float slot = (along - 0.222) / 0.021 + (up - 0.45) * 1.3;
	float gill = step(abs(slot - 2.0), 2.45) * (1.0 - smoothstep(0.10, 0.17, abs(fract(slot + 0.5) - 0.5))) * step(0.27, up) * step(up, 0.62);
	c = mix(c, ink_colour, gill);
	// nostril
	c = mix(c, ink_colour, step(distance(vec2(along * 3.4, up * 0.55), vec2(0.030 * 3.4, 0.36 * 0.55)), 0.014));
	if (part.r < 0.5 && part.g < 0.25 && along > 0.0505 && along < 0.166) { // inside the mouth, hidden by the jaw until it drops
		float lip = 0.345 * smoothstep(0.050, 0.085, along);
		c = mix(c, paint_in(mouth) * mix(0.55, 1.0, step(0.10, up)), step(up, lip));
		c = mix(c, ink_colour, 1.0 - smoothstep(0.006, 0.014, abs(up - lip)));
	}
	if (part.r > 0.5 && part.g < 0.25) {
		c = mix(c, ink_colour, smoothstep(0.312, 0.322, v)); // the lip, which is all you see of a shut mouth
		c = mix(c, paint_in(mouth) * mix(0.70, 1.15, step(v, 0.17)), smoothstep(0.10, 0.12, part.b)); // the inside, with a tongue
	}
	if (part.g > 0.25) { // fins
		c = top;
	}
	if (part.g > 0.75) {
		c = vec3(0.93, 0.92, 0.84);
	}
	if (part.b > 0.7) {
		c = mix(ink_colour, vec3(0.9), step(0.52, along) * step(along, 0.80) * step(0.80, v) * step(v, 0.90));
	}
	c = mix(c, vec3(1.0, 0.30, 0.18), sting * 0.75);
	ALBEDO = paint_out(c);
	if (night.y > 0.01) { // plankton lights up along its sides as it cuts through the water
		float edge = 1.0 - abs(dot(normalize(NORMAL), VIEW));
		float streak = 0.5 + 0.5 * sin(along * 46.0 - swim * 2.0 + sin(up * 14.0) * 1.3);
		float glow = smoothstep(0.35, 0.95, edge + 0.25 * streak * worn) * (1.0 - smoothstep(-0.15, 0.05, high)) * min(effort, 1.4);
		EMISSION = paint_out(vec3(0.010, 0.230, 0.240) * glow * night.y);
	}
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
