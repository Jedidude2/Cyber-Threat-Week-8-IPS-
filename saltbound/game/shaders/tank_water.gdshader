shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled, shadows_disabled, ambient_light_disabled;
// The water in a fish tank. It stays level while the raft tips, and slops a little.
// In the mesh UV2.x is 1 on the sheet on top, UV2.y says how much a point goes up and down with it, and UV.y is metres below the top.

#include "ink.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap_anisotropic, repeat_enable; // red: white strokes, green: ink, blue: height
uniform vec3 deep : source_color = vec3(0.05, 0.36, 0.42);
uniform vec3 shallow : source_color = vec3(0.42, 0.86, 0.80);
uniform vec2 tilt = vec2(0.0); // how far it is off level, along the tank and across it
uniform float along = 0.0; // where the middle of this piece is, measured from the middle of the whole tank
uniform float half_long = 0.75;
uniform float middle_z = -0.33;
uniform float stir : hint_range(0.0, 1.0) = 0.12;
uniform float lamp : hint_range(0.0, 1.0) = 0.0;

varying vec2 spot;
varying float sheet;

void vertex() {
	vec2 p = vec2(VERTEX.x + along, VERTEX.z - middle_z);
	float most = 0.055;
	float lift = p.x * clamp(tilt.x, -most / half_long, most / half_long) + p.y * clamp(tilt.y, -0.12, 0.12);
	lift += (0.0035 + 0.016 * stir) * (sin(p.x * 7.0 + TIME * 3.3) + 0.6 * sin(p.x * 13.0 - TIME * 4.7 + p.y * 9.0));
	VERTEX.y += lift * UV2.y;
	spot = p;
	sheet = UV2.x;
}

void fragment() {
	float t = TIME;
	if (sheet > 0.5) {
		vec3 marks = texture(strokes, spot / 1.3 + vec2(t * 0.02, sin(t * 0.7) * 0.02)).rgb;
		vec3 other = texture(strokes, spot.yx / 0.9 - vec2(t * 0.013, 0.3)).rgb;
		vec3 c = mix(paint_in(deep), paint_in(shallow), ink_steps(clamp(0.35 + marks.b * 0.5 + other.b * 0.4, 0.0, 0.999), 4.0));
		float white = smoothstep(0.50 - stir * 0.3, 0.60 - stir * 0.3, marks.b * other.b * 1.9);
		c = mix(c, vec3(0.80, 0.90, 0.84), max(white, smoothstep(0.35, 0.6, marks.r) * 0.8));
		ALBEDO = paint_out(c);
		ALPHA = clamp(0.40 + 0.5 * white, 0.0, 0.95);
	} else {
		float below = UV.y;
		vec3 c = mix(paint_in(shallow), paint_in(deep), smoothstep(0.0, 0.85, below));
		// light from the ripples runs down through it
		float ray = texture(strokes, vec2(spot.x * 0.55 + below * 0.22 + t * 0.012, 0.13)).b * texture(strokes, vec2(spot.x * 0.9 - t * 0.017, 0.61)).b;
		float bright = smoothstep(0.24, 0.44, ray) * (1.0 - smoothstep(0.1, 0.75, below));
		c = mix(c, vec3(0.75, 0.95, 0.88), bright * 0.6);
		float line = 1.0 - smoothstep(0.006, 0.010, below); // where the water meets the glass
		float foam = smoothstep(0.010, 0.014, below) * (1.0 - smoothstep(0.022, 0.028, below));
		c = mix(c, vec3(0.86, 0.95, 0.90), foam);
		c = mix(c, vec3(0.01, 0.03, 0.04), line);
		ALBEDO = paint_out(c);
		ALPHA = clamp(0.17 + 0.14 * below + 0.16 * bright + 0.6 * foam + 0.75 * line, 0.0, 0.95);
	}
	EMISSION = ALBEDO * 0.35 * lamp;
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(vec3(0.0, 1.0, 0.0), 1.0, LIGHT_COLOR, 0.7);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, 0.5 * ATTENUATION);
	}
}
