shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Sea rocks. The picture is laid on from three sides, so the rock needs no map of its own.
// White where birds sit, black, pale and weedy bands at the waterline, dancing light under water.
// Vertex colour: red is how much the birds have been there, green is grit that has gathered, blue darkens the cracks.

#include "ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable; // the sea's pen strokes. Blue is a soft noise
uniform float tile = 4.2;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 white : source_color = vec3(0.90, 0.89, 0.82);
uniform vec3 weed : source_color = vec3(0.30, 0.33, 0.10);
uniform vec3 shells : source_color = vec3(0.72, 0.70, 0.62);
uniform vec3 rust : source_color = vec3(0.70, 0.46, 0.16);

varying vec3 spot;
varying vec3 facing;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 w = abs(n);
	w = max(w * w * w * w - 0.04, vec3(0.0));
	w /= w.x + w.y + w.z;
	vec3 p = spot / tile;
	vec3 c = paint_in(texture(picture, vec2(p.z, -p.y)).rgb) * w.x + paint_in(texture(picture, p.xz * 0.9).rgb) * w.y
			+ paint_in(texture(picture, vec2(p.x, -p.y) + 0.37).rgb) * w.z;
	c *= paint_in(tint);
	float light = dot(c, vec3(0.3, 0.6, 0.1));
	float side = w.x > w.z ? spot.z : spot.x;
	float blot = texture(strokes, spot.xz / 17.0 + spot.y * 0.03).b - 0.5;
	float streak = texture(strokes, vec2(side / 5.5, spot.y / 46.0 + 0.2)).b - 0.5;
	float fine = texture(strokes, vec2(side / 2.3, spot.y / 21.0 + 0.6)).b - 0.5;

	// lichen, on the dry sides
	float lichen = smoothstep(0.17, 0.20, blot + (light - 0.10) * 0.7) * smoothstep(2.2, 4.0, spot.y);
	c = mix(c, paint_in(rust) * (0.35 + light * 2.6), lichen * 0.75);

	// the birds' own whitewash, run down from every ledge
	float steep = smoothstep(0.85, 0.50, n.y); // it only runs down where it is steep, and the sea washes the low parts clean
	float mess = COLOR.r * 1.15 + mix(blot * 0.75 + fine * 0.10, streak * 1.25 + fine * 0.55, steep) + (light - 0.11) * 1.1
			- 0.40 * (1.0 - steep * 0.7) * smoothstep(2.6, 1.0, spot.y);
	float rim = clamp(fwidth(mess), 0.02, 0.3);
	float is_white = smoothstep(0.42 - rim, 0.42 + rim, mess);
	c *= 1.0 - 0.5 * (1.0 - smoothstep(0.0, rim * 1.6 + 0.02, abs(mess - 0.42)));
	c = mix(c, paint_in(white) * (0.72 + min(light * 2.4, 0.36)), is_white * 0.94);

	// bands left by the tide
	float wob = blot * 0.75 + fine * 0.35;
	float high = spot.y + wob;
	c *= mix(1.0, 0.42, smoothstep(1.75, 1.45, high) * smoothstep(-0.6, 0.2, high));
	float crust = smoothstep(0.92, 0.80, high) * smoothstep(0.25, 0.38, high) * smoothstep(0.02, 0.10, fine + streak * 0.6 + light * 0.9);
	c = mix(c, paint_in(shells) * (0.55 + light * 1.8), crust * 0.8);
	float green = smoothstep(0.34, 0.20, high) * smoothstep(-3.6, -1.6, spot.y);
	c = mix(c, paint_in(weed) * (0.45 + light * 3.0 + fine * 0.8), green * 0.85);

	c = mix(c, vec3(0.42, 0.33, 0.20) * (0.8 + blot * 0.6), smoothstep(0.45, 0.55, COLOR.g + blot * 0.5));
	c *= COLOR.b;
	if (spot.y < 0.1) {
		vec2 drift = vec2(TIME * 0.05, TIME * 0.035);
		float web = max(texture(strokes, spot.xz / 7.0 + drift).r, texture(strokes, spot.zx / 9.0 - drift).r);
		c += c * web * 1.1 * (1.0 - smoothstep(-0.4, 0.05, spot.y)) * smoothstep(-9.0, -2.0, spot.y) * max(n.y, 0.0);
	}
	c *= mix(vec3(1.0), vec3(0.62, 0.92, 0.92), 1.0 - smoothstep(-3.0, 0.0, spot.y));
	ALBEDO = paint_out(c);
	ROUGHNESS = 1.0;
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	lit *= mix(0.35, 1.0, smoothstep(-5.0, 0.0, spot.y));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(mat3(INV_VIEW_MATRIX) * NORMAL, spot.y, LIGHT_COLOR, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
