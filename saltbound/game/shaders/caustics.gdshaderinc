// Light under water, for the paint of anything that stands below the surface: the sea bed, coral, a wreck.
// The material needs the picture:  light_net = assets/textures/net.webp   (workshop/build/reef.gd, Reef.wet(material), sets it)
//
//   In fragment():  c *= water_tint(spot.y);                      colours turn bluer the deeper you go
//                   net = sea_net(spot, n);                     net is a varying float, spot is the place in the world, n faces the way of the surface, in the world
//   In light():     DIFFUSE_LIGHT += sea_day(n, spot.y, LIGHT_COLOR, lit, net);   in place of ink_day(n, y, LIGHT_COLOR, lit)
//
// Include ink.gdshaderinc first.

uniform sampler2D light_net : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float net_strength : hint_range(0.0, 3.0) = 1.0;

// The water takes the red out first. y is the height in metres, 0 at the surface.
vec3 water_tint(float y) {
	return exp(clamp(y, -14.0, 0.0) * vec3(0.045, 0.012, 0.004));
}

// The moving net of light that waves throw on the bottom, 0 to about 1.5. Soft and faint further down, and none on what faces away.
float sea_net(vec3 p, vec3 n) {
	float deep = clamp(-p.y, 0.0, 12.0);
	vec2 q = p.xz - sun_direction.xz / max(sun_direction.y, 0.45) * p.y * 0.75; // it slants with the sun
	float t = TIME;
	q += 0.16 * vec2(sin(q.y * 1.3 + t * 0.9), cos(q.x * 1.1 - t * 0.8)) + 0.05 * vec2(sin(q.y * 3.7 - t * 1.7), sin(q.x * 3.1 + t * 1.5));
	float blur = deep * 0.10;
	float a = texture(light_net, q / 4.6 + vec2(0.021, 0.013) * t, blur).r;
	float b = texture(light_net, vec2(q.y, -q.x) / 6.8 + vec2(-0.016, 0.019) * t, blur).r;
	float web = max(a, b * 0.75) + a * b;
	return web * net_strength * (1.0 - smoothstep(-0.35, 0.05, p.y)) * mix(1.0, 0.38, deep / 12.0) * smoothstep(-0.15, 0.55, n.y);
}

// How much sun is left at this depth.
float sea_sun(float y) {
	return mix(0.46, 0.92, smoothstep(-11.0, -0.5, y));
}

// Daylight down here. Like ink_day, with the net of light added. The water spreads the light about, so the shade is softer and paler than on land.
vec3 sea_day(vec3 n, float y, vec3 light_colour, float sun, float net) {
	vec3 dry = ink_day(n, y, light_colour, sun);
	float under = 1.0 - smoothstep(-0.6, 0.1, y);
	vec3 air = ink_air(n, y);
	float grey = dot(air, vec3(0.30, 0.45, 0.25));
	air = mix(air, vec3(grey) * vec3(1.08, 1.0, 1.04), 0.60) * 1.9;
	vec3 beam = vec3(0.90, 1.02, 1.22) * (0.54 + net * 1.6) * sea_sun(y);
	return mix(dry, ink_sum(air, beam * sun), under);
}

// The light under water comes down steeper than the sun stands. Use this in place of LIGHT, both in the world.
vec3 sea_bend(vec3 towards_sun) {
	return normalize(towards_sun + vec3(0.0, 0.85, 0.0));
}
