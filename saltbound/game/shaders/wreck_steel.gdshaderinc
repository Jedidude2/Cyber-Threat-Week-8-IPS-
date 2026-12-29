// Plates, rivets and rust. wreck.gdshader wears it outdoors and wreck_inside.gdshader indoors.

#include "wreck.gdshaderinc"

uniform sampler2D steel : filter_linear_mipmap_anisotropic, repeat_enable; // red: tone, green: how long the paint holds on, blue: 1 minus the pen
uniform float shine : hint_range(0.0, 1.0) = 0.10;

void vertex() {
	WRECK_VERTEX
}

void fragment() {
	vec3 n = normalize(way);
	vec3 t = texture(steel, UV / 4.0).rgb;
	vec3 t2 = texture(steel, UV.yx / 9.3 + 0.37).rgb;
	float worn = clamp(age + 0.16 * (1.0 - smoothstep(-0.2, 1.1, spot.y)) + (t2.g - 0.5) * 0.36, 0.0, 1.0);
	float w = clamp(fwidth(t.g) * 0.9, 0.015, 0.35);
	float holds = t.g - worn;
	float paint = smoothstep(-w, w, holds);

	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * mix(0.62, 1.22, smoothstep(0.62, 0.98, t.r));
	c = mix(c, c * 1.5 + 0.03, (1.0 - smoothstep(0.0, 0.05 + w, holds)) * paint * 0.6); // the lip of the paint catches light
	float r = ink_steps(clamp(t2.g * 0.65 + t.r * 0.9 - 0.42, 0.0, 0.999), 3.0);
	vec3 rust = r < 0.5 ? mix(vec3(0.045, 0.014, 0.008), vec3(0.150, 0.046, 0.014), r * 2.0) : mix(vec3(0.150, 0.046, 0.014), vec3(0.390, 0.150, 0.036), r * 2.0 - 1.0);
	c = mix(rust, c, paint);
	float lip = 1.0 - smoothstep(0.0, w + 0.03, abs(holds + 0.02));
	c *= 1.0 - 0.72 * lip * (1.0 - smoothstep(0.2, 0.6, w));
	c = mix(vec3(0.006, 0.005, 0.008), c, t.b);

	c = wreck_overgrown(c, n);
	c += c * wreck_dance(n) * 1.3;
	float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
	c *= 1.0 - 0.45 * shade * ink_hatch(spot, n, 0.045);
	ALBEDO = paint_out(c);
	EMISSION = wreck_lamps(c, n);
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
	} else if (SPECULAR_AMOUNT > 0.01) { // the lamps along the cable have none, so they light you and not the walls a second time
		DIFFUSE_LIGHT += ink_lamp_on(wreck_day(mat3(INV_VIEW_MATRIX) * NORMAL, 0.0), LIGHT_COLOR, lit * ATTENUATION);
	}
}
