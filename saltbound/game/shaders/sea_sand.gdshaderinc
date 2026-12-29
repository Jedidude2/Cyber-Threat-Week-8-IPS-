// The sandy bottom: patches of pale, grey, green and shelly sand, with ripples the swell has drawn in it.
// Used by the sea bed, by the island below the tide line and by the sand in the reef garden, so they all join up.

// p is the place in metres. flat_ is 1 where ripples may form and 0 on slopes. tilt is how the ripples lean the surface, to add to its normal.
vec3 sea_sand(vec2 p, sampler2D sand, sampler2D blots, float flat_, out vec2 tilt) {
	vec3 c = paint_in(texture(sand, p / 3.4).rgb);
	c = mix(c, paint_in(texture(sand, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 9.3).rgb), 0.45);
	float a = texture(blots, p / 57.0).b;
	float b = texture(blots, p.yx / 31.0 + 0.37).b;
	float near = texture(blots, p / 11.0 + 0.61).b;
	float grain = dot(c, vec3(0.4)) - 0.25;
	// big soft shapes with a drawn edge
	float dark = a + (near - 0.5) * 0.35 + grain * 0.35;
	float e = clamp(fwidth(dark), 0.01, 0.2);
	vec3 tint = mix(vec3(0.80, 0.80, 0.70), vec3(0.36, 0.40, 0.36), smoothstep(0.56 - e, 0.56 + e, dark));
	float green = b + (near - 0.5) * 0.45 - grain * 0.4;
	tint = mix(tint, vec3(0.30, 0.44, 0.22), smoothstep(0.60 - e, 0.60 + e, green) * 0.75);
	tint = mix(tint, vec3(0.86, 0.66, 0.54), (1.0 - smoothstep(0.38 - e, 0.38 + e, b + (near - 0.5) * 0.5 + grain * 0.4)) * 0.8);
	c *= tint;
	// ripples
	float often = smoothstep(0.44, 0.58, 1.0 - a + (b - 0.5) * 0.6) * flat_;
	vec2 dir = vec2(0.93, 0.36);
	float x = dot(p, dir) / 0.44 + (near - 0.5) * 0.9 + (b - 0.5) * 3.2 + sin(p.x * 0.35 - p.y * 0.5) * 0.5;
	float w = fwidth(x);
	float seen = often * (1.0 - smoothstep(0.20, 0.55, w));
	float s = fract(x);
	float hill = s < 0.68 ? s / 0.68 : (1.0 - s) / 0.32; // long side and steep side
	tilt = dir * (s < 0.68 ? -0.22 : 0.50) * seen * smoothstep(0.0, 0.18, min(hill, 1.0 - hill) + 0.06);
	float line = (1.0 - smoothstep(0.05, 0.05 + max(w * 1.3, 0.035), abs(s - 0.97))) * smoothstep(0.30, 0.55, sin(p.x * 1.7 + p.y * 2.3 + floor(x) * 2.1) * 0.5 + 0.75);
	c *= 1.0 - 0.50 * line * seen;
	c *= 1.0 + 0.16 * seen * (hill - 0.45);
	return c;
}
