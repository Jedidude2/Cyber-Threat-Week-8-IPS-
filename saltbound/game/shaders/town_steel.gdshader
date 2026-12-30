shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Painted steel in Container Town: the hull, containers, cranes and rails. The paint wears off with age and rust shows
// through. Where the mesh says so, the sheet is ridged like the side of a container.

#include "town_light.gdshaderinc"

uniform sampler2D steel : filter_linear_mipmap_anisotropic, repeat_enable; // red: tone, green: how long the paint holds on, blue: 1 minus the pen

const float RIDGE = 0.28; // metres from one ridge to the next

void vertex() {
	TOWN_VERTEX
}

void fragment() {
	vec3 t = texture(steel, UV / 4.0).rgb;
	vec3 t2 = texture(steel, UV.yx / 9.3 + 0.37).rgb;
	float ridged = 1.0 - corner;
	float worn = clamp(given.a + (t2.g - 0.5) * 0.36, 0.0, 1.0);

	// a ridge is a flat top, a slope, a flat valley and a slope
	float along = UV.x / RIDGE;
	float wide = fwidth(along);
	float seen = ridged * (1.0 - smoothstep(0.22, 0.55, wide));
	float p = fract(along);
	float slope_a = smoothstep(0.36 - wide, 0.36 + wide, p) - smoothstep(0.50 - wide, 0.50 + wide, p);
	float slope_b = smoothstep(0.86 - wide, 0.86 + wide, p);
	float valley = smoothstep(0.43, 0.43 + wide, p) - smoothstep(0.93 - wide, 0.93, p);
	float bent = 1.0 - seen * (0.40 * slope_a - 0.10 * slope_b + 0.13 * valley);
	worn += ridged * 0.07 * valley;

	// rust is loud from far off, where it makes a wall look big. Near by it keeps quiet, so that people and signs stand out from it
	float loud = mix(0.34, 1.0, smoothstep(14.0, 85.0, length(VERTEX)));
	float w = clamp(fwidth(t.g) * 0.9, 0.015, 0.35);
	float holds = t.g - worn;
	float paint = smoothstep(-w, w, holds);
	vec3 c = COLOR.rgb * mix(0.97, mix(0.66, 1.20, smoothstep(0.62, 0.98, t.r)), 0.35 + 0.65 * loud);
	c = mix(c, c * 1.5 + 0.03, (1.0 - smoothstep(0.0, 0.05 + w, holds)) * paint * 0.6); // the lip of the paint catches light
	float r = ink_steps(clamp(t2.g * 0.65 + t.r * 0.9 - 0.42, 0.0, 0.999), 3.0);
	vec3 rust = r < 0.5 ? mix(vec3(0.060, 0.020, 0.010), vec3(0.170, 0.055, 0.016), r * 2.0) : mix(vec3(0.170, 0.055, 0.016), vec3(0.390, 0.150, 0.036), r * 2.0 - 1.0);
	c = mix(mix(c * 0.62, rust, loud * 0.75 + 0.25), c, max(paint, 1.0 - loud * 1.6));
	float lip = 1.0 - smoothstep(0.0, w + 0.03, abs(holds + 0.02));
	c *= 1.0 - 0.72 * loud * lip * (1.0 - smoothstep(0.2, 0.6, w));
	c = mix(vec3(0.006, 0.005, 0.008), c, mix(t.b, 1.0, ridged)); // a container has no welds across it
	c *= bent;
	// the pen goes down both edges of every ridge
	float e = min(abs(p - 0.36), abs(p - 0.86));
	float line = 1.0 - smoothstep(0.030, 0.030 + wide * 1.2, e);
	c *= 1.0 - 0.80 * line * seen * step(0.28, fract(sin(floor(along) * 7.13 + floor(UV.y * 1.7) * 3.7) * 43.7) + t.g * 0.6);

	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float shade = 1.0 - smoothstep(-0.05, 0.20, dot(n, sun_direction));
	c *= 1.0 - 0.40 * shade * ink_hatch(spot, facing, 0.045);
	ALBEDO = paint_out(ink_wet(c, n));
	ROUGHNESS = 1.0;
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	lit += 0.12 * smoothstep(0.970, 0.985, dot(NORMAL, normalize(LIGHT + VIEW)));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += town_day(mat3(INV_VIEW_MATRIX) * NORMAL, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else if (SPECULAR_AMOUNT > 0.01) { // the town's own lamps have none: they are for people, and their light on the walls is painted on
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
