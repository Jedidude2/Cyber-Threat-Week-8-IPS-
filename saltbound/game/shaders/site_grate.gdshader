shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// A deck of steel grating that you can see the waves through. From far off the holes are too small to see, so it closes up.

#include "wreck.gdshaderinc"

uniform vec2 mesh = vec2(0.045, 0.12); // metres from bar to bar, and from rod to rod
uniform float open = 0.62; // how much of it is holes

void vertex() {
	WRECK_VERTEX
}

void fragment() {
	vec2 p = UV / mesh;
	vec2 wide = fwidth(p);
	float far = smoothstep(0.30, 0.75, max(wide.x, wide.y));
	vec2 q = abs(fract(p) - 0.5) * 2.0; // 1 on a bar, 0 in the middle of a hole
	float solid = max(smoothstep(open - wide.x, open + wide.x, q.x), smoothstep(0.82 - wide.y, 0.82 + wide.y, q.y));
	if (solid < 0.5 && far < 0.5) {
		discard;
	}
	vec3 n = normalize(way);
	vec3 g = texture(growth, spot.xz / 2.1).rgb;
	vec3 c = mix(vec3(0.110, 0.046, 0.022), pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)), smoothstep(0.35, 0.6, g.g + 0.15));
	c *= mix(1.0, 0.55, far);
	c = wreck_overgrown(c, n);
	c += c * wreck_dance(n);
	ALBEDO = paint_out(ink_wet(c, vec3(0.0, smoothstep(-0.2, 0.3, spot.y), 0.0)));
	ROUGHNESS = 1.0;
}

void light() {
	float lit = ink_light(dot(NORMAL, LIGHT));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += wreck_day(mat3(INV_VIEW_MATRIX) * NORMAL, lit * smoothstep(0.25, 0.6, ATTENUATION));
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, lit * ATTENUATION);
	}
}
