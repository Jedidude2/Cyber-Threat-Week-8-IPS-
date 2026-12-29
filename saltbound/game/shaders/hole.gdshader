shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, shadows_disabled;
// A hole in the sand, drawn on a flat round sheet that lies on the ground. For every point it works out where your look would hit
// the sides or the bottom if the hole were really there, so it is as deep as it seems from wherever you stand.

#include "ink.gdshaderinc"

uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wide = 0.44; // metres from the middle to the edge
uniform float deep = 0.6; // metres down
uniform float lid : hint_range(0.0, 1.0) = 0.0; // 1 shows the lid of a chest at the bottom

varying vec3 at;
varying vec3 look;

void vertex() {
	mat3 turn = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	at = VERTEX;
	look = transpose(turn) * ((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD);
}

void fragment() {
	vec3 d = normalize(look);
	float around = length(at.xz);
	if (d.y > -0.02 || around > wide * 1.02) {
		discard;
	}
	// the sides lean in: wide at the top, three quarters of that at the bottom
	float lean = 0.26 * wide / max(deep, 0.01);
	float a = dot(d.xz, d.xz) - lean * lean * d.y * d.y;
	float r0 = wide;
	float b = dot(at.xz, d.xz) - lean * d.y * r0;
	float c = dot(at.xz, at.xz) - r0 * r0;
	float root = sqrt(max(b * b - a * c, 0.0));
	float side = abs(a) > 0.0001 ? (-b + root) / a : 1e6;
	side = side < 0.0 ? 1e6 : side;
	float base = deep / max(-d.y, 0.001);
	bool floor_hit = base < side;
	float t = min(side, base);
	vec3 p = at + d * t;
	float depth = clamp(-p.y / max(deep, 0.01), 0.0, 1.0);
	float turn_at = atan(p.z, p.x);
	vec3 paint;
	vec3 n;
	if (floor_hit) {
		n = vec3(0.0, 1.0, 0.0);
		paint = paint_in(texture(sand, p.xz * 0.55).rgb) * 0.52;
		if (lid > 0.5) { // planks and two iron bands, with sand still lying in the corners
			vec2 q = p.xz / (wide * 0.72);
			float heap = length(q) + 0.10 * sin(turn_at * 5.0) + 0.06 * sin(turn_at * 11.0 + 2.0);
			vec3 planks = paint_in(texture(wood, vec2(p.x * 0.9, p.z * 1.6)).rgb) * vec3(1.10, 0.72, 0.52);
			float gap = smoothstep(0.90, 0.97, abs(fract(p.z / 0.105) - 0.5) * 2.0);
			float band = 1.0 - smoothstep(0.030, 0.036, abs(abs(p.x) - 0.155));
			float edge = smoothstep(0.024, 0.030, abs(abs(p.x) - 0.155)) * band;
			float nail = 1.0 - smoothstep(0.009, 0.013, length(vec2(abs(abs(p.x) - 0.155), (fract(p.z / 0.105 + 0.5) - 0.5) * 0.105)));
			planks = mix(planks * (1.0 - 0.8 * gap), vec3(0.115, 0.105, 0.11) * (1.0 - 0.7 * edge) + 0.16 * nail, band);
			paint = mix(planks * 0.9, paint, smoothstep(0.86, 0.90, heap));
		}
	} else {
		vec2 out_way = normalize(p.xz);
		n = normalize(vec3(-out_way.x, 0.35, -out_way.y));
		vec2 uv = vec2(turn_at * wide * 0.8, p.y * 1.3);
		paint = paint_in(texture(sand, uv).rgb) * mix(0.86, 0.46, depth);
		float layer = p.y * 21.0 + 0.8 * sin(turn_at * 3.0) + 0.4 * sin(turn_at * 7.0);
		paint *= 1.0 - 0.30 * (1.0 - smoothstep(0.10, 0.22, abs(fract(layer) - 0.5) * 2.0)) * smoothstep(0.08, 0.2, depth); // marks of the spade
		paint *= mix(vec3(1.0), vec3(0.62, 0.60, 0.62), smoothstep(0.35, 0.55, depth + 0.05 * sin(turn_at * 4.0))); // it is damp further down
	}
	paint *= mix(1.0, 0.55, depth);
	vec3 turned = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	NORMAL = normalize((VIEW_MATRIX * vec4(turned, 0.0)).xyz);
	// how much sun gets down there: a look from this point towards the sun has to come out of the mouth of the hole
	vec3 s = transpose(mat3(MODEL_MATRIX[0].xyz, MODEL_MATRIX[1].xyz, MODEL_MATRIX[2].xyz)) * sun_direction;
	vec2 mouth = p.xz + s.xz * (-p.y / max(s.y, 0.02));
	float sun = smoothstep(wide * 1.02, wide * 0.94, length(mouth));
	paint *= mix(0.42, 1.0, sun);
	float ink = smoothstep(wide * 0.955, wide * 0.985, around);
	ALBEDO = paint_out(mix(paint, vec3(0.006, 0.005, 0.006), ink * 0.85));
	ROUGHNESS = 1.0;
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT) * 0.5 + 0.5);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, 1.0, LIGHT_COLOR, lit);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
