// Anything painted that has stood in the sea for years: stone under whitewash, thin aluminium, plain iron. The paint comes off in
// scabs and shows what is under it. site.gdshader wears it outdoors and site_inside.gdshader in rooms.
//   COLOR rgb is what it was painted, a how much of the sky reaches it. CUSTOM0.z is how much of the paint has gone.

#include "wreck.gdshaderinc"

uniform sampler2D steel : filter_linear_mipmap_anisotropic, repeat_enable; // red: tone, green: how long the paint holds on, blue: 1 minus the pen
uniform float tile = 4.0; // metres for one picture
uniform float shine : hint_range(0.0, 1.0) = 0.10;
uniform vec3 under_dark : source_color = vec3(0.235, 0.125, 0.09);
uniform vec3 under_mid : source_color = vec3(0.425, 0.235, 0.125);
uniform vec3 under_light : source_color = vec3(0.66, 0.425, 0.21);
uniform float runs = 0.0; // how far rust has run down from the bolts

void vertex() {
	WRECK_VERTEX
}

void fragment() {
	vec3 n = normalize(way);
	vec3 t = texture(steel, UV / tile).rgb;
	vec3 t2 = texture(steel, UV.yx / (tile * 2.3) + 0.37).rgb;
	float worn = clamp(age + 0.16 * (1.0 - smoothstep(-0.2, 1.1, spot.y)) + (t2.g - 0.5) * 0.36, 0.0, 1.0);
	float w = clamp(fwidth(t.g) * 0.9, 0.015, 0.35);
	float holds = t.g - worn;
	float paint = smoothstep(-w, w, holds);

	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * mix(0.62, 1.22, smoothstep(0.62, 0.98, t.r + (1.0 - step(0.001, runs)) * 0.12));
	c = mix(c, c * 1.5 + 0.03, (1.0 - smoothstep(0.0, 0.05 + w, holds)) * paint * 0.6);
	if (runs > 0.0) {
		float streak = texture(strokes, vec2((abs(n.x) > abs(n.z) ? spot.z : spot.x) / 2.7, spot.y / 19.0)).b;
		c = mix(c, c * vec3(0.78, 0.55, 0.38), runs * smoothstep(0.55, 0.80, streak) * (1.0 - smoothstep(0.3, 0.8, abs(n.y))));
	}
	float r = ink_steps(clamp(t2.g * 0.45 + t.r * 0.95 - 0.30, 0.0, 0.999), 4.0);
	vec3 dark = paint_in(under_dark);
	vec3 mid = paint_in(under_mid);
	vec3 pale = paint_in(under_light);
	vec3 bare = r < 0.5 ? mix(dark, mid, r * 2.0) : mix(mid, pale, r * 2.0 - 1.0);
	c = mix(bare, c, paint);
	float lip = 1.0 - smoothstep(0.0, w + 0.03, abs(holds + 0.02));
	c *= 1.0 - 0.72 * lip * (1.0 - smoothstep(0.2, 0.6, w));
	c = mix(vec3(0.006, 0.005, 0.008), c, t.b);

	c = wreck_overgrown(c, n);
	c += c * wreck_dance(n) * 1.3;
	float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
	c *= 1.0 - 0.45 * shade * ink_hatch(spot, n, 0.045);
	ALBEDO = paint_out(ink_wet(c, vec3(0.0, smoothstep(-0.2, 0.3, spot.y), 0.0)));
	ROUGHNESS = 1.0;
#ifdef INDOORS
	FOG = wreck_murk(length(VERTEX), CAMERA_POSITION_WORLD);
#endif
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	lit += shine * smoothstep(0.970, 0.985, dot(NORMAL, normalize(LIGHT + VIEW)));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += wreck_day(mat3(INV_VIEW_MATRIX) * NORMAL, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp_on(wreck_day(mat3(INV_VIEW_MATRIX) * NORMAL, 0.0), LIGHT_COLOR, lit * ATTENUATION);
	}
}
