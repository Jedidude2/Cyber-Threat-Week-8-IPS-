// The painted sky, for sky.gdshader and for its reflection in ocean.gdshader.
// The clouds come from real skies, cut out by tools/make_clouds.py: red is how deep inside a cloud you are, green how
// brightly it is lit and blue the pen. The colours are the hour's, so one bank of cloud goes from noon to night.

#include "colour.gdshaderinc"
#include "hour.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_enable; // the first evening, painted whole
uniform sampler2D clouds_evening : filter_linear_mipmap, repeat_enable; // the same clouds without their colour
uniform sampler2D clouds_fair : filter_linear_mipmap, repeat_enable;
uniform sampler2D clouds_storm : filter_linear_mipmap, repeat_enable;

const float SUN_SIZE = 0.042; // radians from the middle to the rim. Bigger than life, the way anyone would draw it
const float MOON_SIZE = 0.050;

vec2 sky_spot(vec3 d, float turn) {
	return vec2(atan(d.x, -d.z) / TAU + turn, clamp(1.0 - asin(clamp(d.y, 0.0, 1.0)) / (PI * 0.5), 0.003, 0.996));
}

vec3 sky_pick(vec3 p) { // three numbers with no pattern to them
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// The first evening, just as it was painted.
vec3 sky_first(vec3 d, float soft) {
	return paint_in(textureLod(picture, sky_spot(d, cloud_turn.x), soft).rgb);
}

vec3 sky_first_strong(vec3 c) {
	c = mix(vec3(dot(c, vec3(0.30, 0.59, 0.11))), c, 1.35);
	return max(mix(vec3(0.42), c, 1.10), vec3(0.0));
}

// Stars, as dabs of paint. They turn round a pole that stands over the open sea.
vec3 sky_stars(vec3 d, float px) {
	const vec3 pole = vec3(-0.31, 0.42, -0.85);
	float a = cloud_turn.w;
	vec3 q = d * cos(a) + cross(pole, d) * sin(a) + pole * dot(pole, d) * (1.0 - cos(a));
	vec3 far = abs(q);
	vec3 face = far.x > far.y && far.x > far.z ? vec3(q.yz / far.x, sign(q.x) * 1.0) : (far.y > far.z ? vec3(q.xz / far.y, sign(q.y) * 2.0) : vec3(q.xy / far.z, sign(q.z) * 3.0));
	vec3 c = vec3(0.0);
	for (int i = 0; i < 2; i++) { // a few big ones, and many small ones
		float n = i == 0 ? 9.0 : 30.0;
		vec2 at = face.xy * n;
		vec3 pick = sky_pick(vec3(floor(at), face.z * 7.0 + float(i) * 31.0));
		vec2 off = abs(fract(at) - 0.5 - (pick.xy - 0.5) * 0.6);
		float big = (i == 0 ? 0.0032 : 0.0017) * (0.55 + 0.9 * pick.z * pick.z) * n;
		float least = px * n * 0.8;
		float r = max(big, least);
		float dab = 1.0 - smoothstep(r * 0.55, r, length(off));
		if (i == 0) { // the bright ones sparkle to four points
			dab = max(dab, (1.0 - smoothstep(0.0, r * 3.6, off.x + off.y * 9.0)) * 0.8);
			dab = max(dab, (1.0 - smoothstep(0.0, r * 3.6, off.y + off.x * 9.0)) * 0.8);
		}
		float lit = step(i == 0 ? 0.62 : 0.46, fract(pick.x * 7.3 + pick.y * 3.1)) * min(big / r, 1.0);
		c += mix(vec3(0.75, 0.88, 1.0), vec3(1.0, 0.86, 0.66), step(0.72, fract(pick.y * 9.7))) * dab * lit * (i == 0 ? 1.0 : 0.55);
	}
	// the milky way, brushed on
	const vec3 over = vec3(0.6200, 0.5500, 0.5595); // straight out of its middle
	const vec3 along = vec3(-0.6636, 0.7481, 0.0);
	float across = dot(q, over);
	float cloudy = textureLod(clouds_storm, vec2(atan(dot(q, along), dot(q, cross(over, along))) / TAU * 2.0, across * 0.8 + 0.42), 2.0).g;
	float way = exp(-across * across * 26.0) * smoothstep(0.18, 0.75, cloudy + 0.12);
	float lane = exp(-(across + 0.02) * (across + 0.02) * 300.0) * smoothstep(0.62, 0.40, cloudy);
	float brushed = way * (1.0 - lane) * 5.0;
	return c + vec3(0.034, 0.052, 0.092) * (floor(brushed) + smoothstep(0.25, 0.75, fract(brushed))) / 5.0;
}

// Clear air, with whatever shines in it.
vec3 sky_air(vec3 d, float soft, float px) {
	float up = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(sky_low, sky_middle, smoothstep(0.0, 0.30, up));
	c = mix(c, sky_top, smoothstep(0.18, 0.85, up));
	float s = dot(d, sun_at);
	float near = max(s, 0.0);
	float along = max(dot(normalize(d.xz + vec2(0.0001)), normalize(sun_at.xz)), 0.0);
	float glow = 0.55 * pow(near, 9.0) + 0.45 * pow(near, 70.0) + sky_glow.a * along * along * along * exp(-up * 6.5);
	c = mix(c, sky_glow.rgb, clamp(glow, 0.0, 1.0) * smoothstep(-0.30, -0.02, sun_at.y));
	if (soft < 1.0) {
		if (night.x > 0.02) {
			c += sky_stars(d, px) * night.x * smoothstep(0.02, 0.20, up) * (1.0 - smoothstep(0.85, 1.40, storm_at.z));
			// the moon, with its seas and a pen line round it
			float m = dot(d, moon_at);
			c += vec3(0.16, 0.24, 0.36) * night.x * (0.30 * pow(max(m, 0.0), 40.0) + 0.45 * step(0.9925, m) + 0.35 * step(0.9962, m));
			if (m > 0.99) {
				vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), moon_at));
				vec2 at = vec2(dot(d, side), dot(d, cross(moon_at, side))) / MOON_SIZE;
				float r = length(at);
				float w = px / MOON_SIZE;
				float seas = sin(at.x * 3.1 + 0.7) * sin(at.y * 2.7 - 0.9) + 0.6 * sin(at.x * 6.3 - at.y * 4.1 + 1.3) + 0.35 * sin(at.y * 9.0 + at.x * 5.0);
				vec3 face = mix(vec3(0.93, 0.95, 0.90), vec3(0.56, 0.66, 0.74), smoothstep(0.28 - w * 2.0, 0.28 + w * 2.0, seas));
				face = mix(face, vec3(0.70, 0.78, 0.84), smoothstep(0.72, 0.72 + w * 2.0, r + 0.10 * at.x - 0.12 * at.y));
				c = mix(c, vec3(0.012, 0.020, 0.045), (1.0 - smoothstep(1.06, 1.06 + w * 1.5, r)) * night.x);
				c = mix(c, face, (1.0 - smoothstep(1.0 - w, 1.0 + w, r)) * night.x);
			}
		}
		float bare = (1.0 - cloud_grow.w) * smoothstep(-0.06, 0.0, sun_at.y);
		if (s > 0.96 && bare > 0.0) {
			vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), sun_at));
			vec2 at = vec2(dot(d, side), dot(d, cross(sun_at, side)));
			float turn = atan(at.x, at.y);
			float r = length(at) / SUN_SIZE * (1.0 + 0.018 * sin(turn * 7.0) + 0.012 * sin(turn * 16.0 + 2.0));
			float w = px / SUN_SIZE;
			c = mix(c, mix(c, sky_glow.rgb, 0.55), (1.0 - smoothstep(2.5 - w, 2.5 + w, r)) * bare);
			c = mix(c, sky_glow.rgb * 1.05, (1.0 - smoothstep(1.55 - w, 1.55 + w, r)) * bare);
			c = mix(c, mix(sky_glow.rgb, vec3(1.0, 0.98, 0.90), 0.82) * 1.12, (1.0 - smoothstep(1.0 - w, 1.0 + w, r)) * bare);
		}
	}
	return c;
}

// The sky at this hour. soft is how blurred to paint it, and px the size of a pixel in radians.
vec3 sky_now(vec3 d, float soft, float px) {
	float up = clamp(d.y, 0.0, 1.0);
	vec3 c = sky_air(d, soft, px);
	float w = 0.030 + 0.055 * soft; // how soft the edge of a cloud is
	float cover = 0.0;
	float tone = 0.0;
	float line = 1.0;
	float thick = 0.0;
	if (cloud_grow.x > 0.001) {
		vec3 t = textureLod(clouds_evening, sky_spot(d, cloud_turn.x), soft).rgb;
		float edge = 1.03 - 0.53 * cloud_grow.x;
		t.r -= (1.0 - cloud_grow.x) * (1.0 - t.g) * 0.75; // a wide bank breaks up where it is thinnest first
		float a = smoothstep(edge - w, edge + w, t.r);
		cover = a;
		tone = t.g;
		line = mix(1.0, t.b, smoothstep(edge - 0.42, edge - 0.1, t.r));
		thick = t.r - edge;
	}
	if (cloud_grow.y > 0.001) {
		vec3 t = textureLod(clouds_fair, sky_spot(d, cloud_turn.y), soft).rgb;
		float edge = 1.03 - 0.53 * cloud_grow.y;
		float a = smoothstep(edge - w, edge + w, t.r);
		tone = mix(tone, t.g, step(cover, a));
		line = min(line, mix(1.0, t.b, smoothstep(edge - 0.30, edge - 0.02, t.r)));
		thick = max(thick, t.r - edge);
		cover = max(cover, a);
	}
	// a squall: a heavy shelf of cloud with towers on it. It comes up over the horizon and then covers everything
	if (storm_at.z > 0.001) {
		float on_top = smoothstep(0.85, 1.40, storm_at.z);
		float wing = sqrt(max(1.0 - dot(normalize(d.xz + vec2(0.0001)), storm_at.xy), 0.0) * storm_at.w); // 0 in the middle, 1 where its rain ends
		vec3 t = textureLod(clouds_storm, sky_spot(d, cloud_turn.z), min(soft, 4.0)).rgb;
		vec3 puff = textureLod(clouds_fair, sky_spot(d, cloud_turn.z + 0.37), min(soft, 4.0)).rgb;
		float foot = mix(storm_at.z * 0.30, -0.5, on_top);
		float head = storm_at.z * (1.0 - 0.58 * smoothstep(0.25, 1.0, wing) - 0.30 * smoothstep(1.0, 1.9, wing));
		float inside = min(head - up + (puff.r - 0.55) * 0.34 * min(storm_at.z, 1.0), (up - foot) * 1.6 + (t.g - 0.5) * 0.10);
		float storm = smoothstep(-w, w, inside);
		float tall = clamp((up - foot) / max(storm_at.z - foot, 0.05), 0.0, 1.0); // 0 at its foot and 1 at the top
		float tones = clamp(mix(t.g, puff.g, smoothstep(0.1, 0.5, tall) * (1.0 - on_top)) * 1.2 - 0.1, 0.0, 0.999);
		tones = mix(floor(tones * 5.0) / 5.0, tones, 0.4);
		vec3 dull = vec3(dot(mix(cloud_dark, sky_middle, 0.4), vec3(0.30, 0.55, 0.15)));
		vec3 heavy = dull * mix(vec3(0.24, 0.29, 0.34), vec3(0.76, 0.84, 0.90), tones) * mix(0.60, 1.0, smoothstep(0.0, 0.30, tall));
		heavy = mix(heavy, dull * vec3(0.16, 0.20, 0.25), (1.0 - mix(puff.b, t.b, on_top)) * 0.7);
		float sunny = smoothstep(0.22, 0.85, tall) * (1.0 - on_top); // its towers still stand in the sun
		heavy = mix(heavy, mix(cloud_dark * 0.8, cloud_lit, tones) * mix(1.0, 0.35, 1.0 - puff.b), sunny * 0.85);
		heavy = mix(heavy, mix(heavy, sky_haze, 0.55), exp(-up * 14.0) * (1.0 - on_top)); // far off
		heavy = mix(heavy, sky_haze, on_top * 0.9 * exp(-up * 7.0)); // the rain hides where the sea ends
		heavy *= 1.0 - 0.75 * (1.0 - smoothstep(0.0, w * 1.4, inside)) * (1.0 - smoothstep(0.3, 1.0, soft)) * smoothstep(0.03, 0.12, up) * (1.0 - on_top); // a dark line along its edge
		heavy += vec3(0.50, 0.58, 0.72) * bolt.y * exp(-2.5 * length(vec2(wing, up - 0.15))) * (0.25 + tones);
		cover *= 1.0 - storm;
		line = mix(line, 1.0, storm);
		c = mix(c, heavy, storm);
	}
	// lit in four flat tones, warmer towards the sun
	float s = max(dot(d, sun_at), 0.0);
	float step_at = tone * 4.0;
	float lit = mix((floor(step_at) + smoothstep(0.35, 0.65, fract(step_at))) / 4.0, tone, 0.35);
	vec3 cloud = mix(cloud_dark, cloud_lit, clamp(lit * 1.15 - 0.05, 0.0, 1.0));
	float warm = clamp((0.75 * s * s * s * s + 0.6 * pow(s, 24.0)) * cloud_glow.a, 0.0, 1.0);
	cloud = mix(cloud, cloud_glow.rgb * mix(0.62, 1.0, lit), warm);
	cloud = mix(cloud, cloud_glow.rgb * 1.15, (1.0 - smoothstep(0.02, 0.16, thick)) * pow(s, 14.0) * cloud_glow.a * 0.8); // a bright rim
	cloud = mix(cloud, mix(sky_low, sky_glow.rgb, warm * 0.5), 0.55 * (1.0 - smoothstep(0.0, 0.20, up)));
	c = mix(c, cloud, cover);
	c = mix(c, min(cloud_dark * 0.42, c * 0.6), (1.0 - line) * 0.62);
	if (soft < 1.0 && bolt.y > 0.01) { // a bolt, drawn in one crooked line
		float turned = atan(d.x, -d.z) - bolt.x;
		turned -= TAU * round(turned / TAU);
		float crook = 0.020 * sin(up * 47.0 + bolt.z * 9.0) + 0.012 * sin(up * 121.0 + bolt.z * 23.0) + 0.05 * (up - 0.1) * sin(bolt.z * 5.0);
		float thick = 0.0016 + 0.0022 * up + px;
		float strike = (1.0 - smoothstep(thick * 0.6, thick, abs(turned - crook))) * step(up, 0.24);
		c = mix(c, vec3(1.0, 1.0, 1.0), strike * smoothstep(0.15, 0.4, bolt.y));
	}
	if (bolt.w > 0.004) { // a rainbow, in flat bands, opposite the sun
		float from = acos(clamp(-dot(d, sun_at), -1.0, 1.0));
		float band = (from - 0.700) / 0.040; // 0 at the violet side and 1 at the red
		vec3 hue = clamp(vec3(1.6 - abs(band * 5.0 - 4.6) * 0.9, 1.5 - abs(band * 5.0 - 2.9) * 0.9, 1.6 - abs(band * 5.0 - 1.2) * 0.9), 0.0, 1.0);
		float seen = smoothstep(-0.10, 0.06, band) * (1.0 - smoothstep(0.94, 1.10, band));
		c += (hue * 0.34 * seen + vec3(0.035) * (1.0 - smoothstep(0.62, 0.72, from))) * bolt.w * light_sun * (1.0 - smoothstep(0.55, 0.75, up));
	}
	return c;
}
