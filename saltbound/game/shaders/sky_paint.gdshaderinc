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

// ---------------------------------------------------------------- a storm

const float TALLER = 6.5; // how many times higher than its underside the cloud of a storm stands

float sky_one(float x) {
	return fract(sin(x * 12.9898) * 43758.5453);
}

// A line with corners in it: how far to the side it is at this height.
float sky_crook(float h, float seed) {
	float a = h * 19.0 + seed * 40.0, b = h * 67.0 + seed * 90.0;
	float i = floor(a), j = floor(b);
	return (mix(sky_one(i), sky_one(i + 1.0), a - i) - 0.5) * 0.085 + (mix(sky_one(j), sky_one(j + 1.0), b - j) - 0.5) * 0.024;
}

// A bolt with its branches. x is its white core, y the ink along the edge and z the glow round it. The whole part of bolt.z
// says how close it is, 0 to 8. One in three stays behind the cloud: then there is only the glow.
vec3 sky_bolt(vec3 d, float px) {
	float seed = fract(bolt.z);
	float big = mix(0.55, 1.7, floor(bolt.z) / 8.0);
	float x = atan(d.x, -d.z) - bolt.x;
	x = (x - TAU * round(x / TAU)) / big;
	float h = d.y / big;
	const float top = 0.30;
	float lean = (seed - 0.5) * 0.7;
	float way = sky_crook(h, seed) + (h - 0.12) * lean;
	float glow = exp(-abs(x - way) * 9.0) * (1.0 - smoothstep(top, top * 2.2, h));
	if (fract(seed * 7.0) < 0.34) {
		return vec3(0.0, 0.0, glow * 1.6 * smoothstep(0.05, 0.25, h));
	}
	float thick = 0.0024 + px / big * 0.9;
	float wide = thick * (0.65 + 1.1 * h / top);
	float off = abs(x - way);
	float there = 1.0 - smoothstep(top * 0.9, top, h);
	float core = (1.0 - smoothstep(wide * 0.6, wide, off)) * there;
	float ink = (1.0 - smoothstep(wide * 2.0, wide * 2.7, off)) * there;
	for (int i = 0; i < 4; i++) {
		float n = float(i);
		float from = top * (0.90 - 0.20 * n);
		float gone = from - h;
		float long = top * (0.22 + 0.30 * sky_one(seed * 50.0 + n));
		if (gone > 0.0 && gone < long && h > 0.0) {
			float to = (sky_one(seed * 31.0 + n * 7.0) > 0.5 ? 1.0 : -1.0) * (0.45 + 0.9 * sky_one(seed * 11.0 + n * 3.0));
			float at = sky_crook(from, seed) + (from - 0.12) * lean + gone * to + (sky_crook(h, seed + n + 1.7) - sky_crook(from, seed + n + 1.7)) * 0.8;
			float w = thick * mix(0.80, 0.25, gone / long);
			off = abs(x - at);
			core = max(core, 1.0 - smoothstep(w * 0.6, w, off));
			ink = max(ink, 1.0 - smoothstep(w * 2.0, w * 2.7, off));
		}
	}
	return vec3(core, ink * (1.0 - core), glow);
}

// The cloud of a storm over the sky c. It has an edge that comes over you, a face that stands above that edge like a wall,
// and a black underside that ends in rags above the horizon. A pale band of light is left there, with curtains of rain across it.
// scripts/weather.gd sends "wall" and "storm_at": which way its near edge lies, and how far off that and the far edge are,
// counted in how high the underside hangs.
vec3 sky_storm(vec3 d, vec3 c, float soft, float px) {
	float up = max(d.y, 0.0);
	bool drawn = soft < 1.0; // the sea only mirrors the big shapes
	float a = dot(d.xz, storm_at.xy);
	float near = wall.y > 0.0 ? wall.y / max(wall.x, 0.004) : wall.y; // it rises out of the horizon, and sinks into it when it goes
	float front = (a - near * up) / sqrt(1.0 + near * near); // the sine of how far you look in under its near edge
	float back = (wall.z * up - a) / sqrt(1.0 + wall.z * wall.z); // and how far you are from its far edge
	float w = drawn ? 0.010 : 0.05;
	float turned = drawn ? atan(d.x, -d.z) / TAU : 0.0;

	float coming = smoothstep(0.0, 1.2, near);
	vec3 soot = cloud_dark * mix(1.0, 0.30, coming);
	float ash = dot(soot, vec3(0.30, 0.55, 0.15));
	soot = mix(soot, ash * vec3(0.62, 1.02, 1.12), 0.6 * coming);

	// its face, with towers on it that still stand in the light
	if (near > 0.0 && front < 0.10) {
		float head = (a * TALLER - near * up) / sqrt(TALLER * TALLER + near * near);
		vec3 puff = vec3(0.6, 0.5, 1.0);
		vec3 bulk = vec3(1.0, 0.5, 1.0);
		if (drawn && head > -0.2) {
			puff = textureLod(clouds_fair, vec2(turned * 2.0 + cloud_turn.z, clamp(0.93 - up * 1.1, 0.2, 0.95)), 0.0).rgb;
			bulk = textureLod(clouds_storm, vec2(turned * 2.0 + cloud_turn.z, 0.10 + 0.78 * abs(fract(up * 0.62 + 0.02) * 2.0 - 1.0)), 0.5).rgb;
		}
		float inside = head + (puff.r - 0.62) * 0.20;
		float tall = clamp(-front / max(head - front, 0.05), 0.0, 1.0); // 0 at the black shelf and 1 at the top
		float heap = smoothstep(0.55, 0.75, puff.r) * smoothstep(0.25, 0.8, tall);
		float tones = clamp(mix(bulk.g, puff.g, heap) * 1.35 - 0.20, 0.0, 0.999);
		tones = mix(floor(tones * 5.0) / 5.0, tones, 0.3);
		vec3 face = mix(soot * 0.75, mix(soot * 2.6, cloud_dark, 0.25), tones);
		face = mix(face, mix(soot * 2.0, cloud_lit, tones * tones), smoothstep(0.55, 1.05, tall + heap * 0.18) * 0.85);
		// the shelf is a roll of cloud, in layers that hang out one under the other
		float layer = clamp(-front * 9.0 + (bulk.g - 0.5) * 0.6, 0.0, 1.0);
		face = mix(soot * mix(0.22, 0.95, floor(layer * 4.0) / 4.0), face, smoothstep(0.50, 1.0, layer));
		face = mix(face, face * 0.35, (1.0 - mix(bulk.b, puff.b, heap)) * 0.75);
		face *= 1.0 - 0.8 * (1.0 - smoothstep(0.0, w * 1.6, inside)) * float(drawn); // a pen line along its top
		c = mix(c, face, smoothstep(-w, w, inside));
	}

	// the underside, laid out flat over your head, with scud flying past below it
	float rough = 0.5;
	float scud = 0.0;
	float rags = 0.5;
	if (drawn) {
		float low = up + 0.12;
		vec2 q = d.xz / low;
		float lod = clamp(log2(260.0 * px / (low * low)), 0.0, 5.0);
		vec2 at = q * 0.085 + wind.zw * 0.00022;
		rough = textureLod(clouds_storm, vec2(at.x, 0.10 + 0.78 * abs(fract(at.y * 2.0) * 2.0 - 1.0)), lod).g;
		at = q * 0.16 + wind.zw * 0.0011;
		scud = smoothstep(0.55, 0.95, textureLod(clouds_fair, vec2(at.y, 0.30 + 0.60 * abs(fract(at.x * 2.0) * 2.0 - 1.0)), lod + 0.5).r);
		rags = textureLod(clouds_storm, vec2(turned * 4.0 + dot(wind.zw, vec2(0.00005)), 0.44 + up * 0.25), 0.5).g;
	}
	float torn = (rags - 0.5) * 0.12 * clamp(2.0 / max(abs(near), 0.1), near > 0.0 ? 0.12 : 0.55, 1.0);
	float covered = smoothstep(-w, w, front + torn) * smoothstep(-w, w, back + torn);
	if (covered > 0.0) {
		float tones = clamp((rough - 0.24) * 1.75, 0.0, 0.999);
		tones = mix(floor(tones * 5.0) / 5.0, tones, 0.30);
		vec3 roof = mix(soot, cloud_lit, tones * mix(0.62, 0.20, coming));
		// behind its lip the cloud hangs down in long rolls, with green light between them
		float passing = smoothstep(-4.0, -0.5, wall.y) * (1.0 - smoothstep(0.8, 2.5, wall.y)) * smoothstep(0.01, 0.06, front);
		float rolls = 0.5 + 0.5 * sin(front * 19.0 + (rough - 0.5) * 9.0 + (rags - 0.5) * 2.0);
		rolls = clamp(rolls * 0.75 + (tones - 0.35) * 0.7, 0.0, 0.999);
		rolls = mix(floor(rolls * 4.0) / 4.0, rolls, 0.35);
		roof = mix(roof, mix(soot * 0.35, cloud_lit * vec3(0.34, 0.52, 0.40), rolls * rolls), passing * 0.9);
		roof = mix(roof, soot * 0.55, scud * 0.75);
		roof *= mix(0.40, 1.0, smoothstep(0.0, 0.07, min(front, back)));

		// the light that is left low down, and how high it reaches
		float lee = smoothstep(-0.25, 0.80, -a);
		float hang = mix(mix(0.060, 0.012, lee), clamp(0.60 * max(a, 0.0) / max(near, 0.3), 0.03, 0.17), coming);
		hang *= 0.30 + 1.4 * rags;
		float light = mix(0.22 + 0.78 * lee, 1.0, coming);
		vec3 pale = mix(sky_low, dot(sky_low, vec3(0.30, 0.59, 0.11)) * vec3(1.05, 1.05, 0.58), 0.65 * coming); // the light comes through a lot of rain
		vec3 band = mix(sky_haze * 0.45, pale, light * exp(-up * 3.0));
		float open = 1.0 - smoothstep(hang - w * 1.2, hang + w * 1.2, up);
		roof *= mix(1.0, 0.35, (1.0 - smoothstep(0.0, 0.05, up - hang)) * float(drawn)); // blackest where the rags hang
		vec3 lid = mix(roof, band, open); // not "below": sky.gdshader has a uniform of that name, and the full version would take that one

		c = mix(c, lid, covered);
	}

	// curtains of rain, all round once it is over you. They slant the way the wind goes
	float under = max(covered, (1.0 - smoothstep(-1.5, 0.5, wall.y)) * step(0.5, wall.z));
	if (under > 0.0 && up < 0.32) {
		float lee = smoothstep(-0.25, 0.80, -a) * (1.0 - coming);
		float lean = dot(wind.xy, normalize(vec2(-d.z, d.x) + vec2(0.0001))) * mix(0.022, 0.011, lee);
		float curtain = 0.30;
		if (drawn) {
			float across = turned + up * lean;
			float broad = textureLod(clouds_storm, vec2(across * 3.0 + TIME * 0.0009, 0.62), 2.0).g;
			float fine = textureLod(clouds_storm, vec2(across * 17.0 + TIME * 0.003, 0.30 + up * 0.04), 1.0).g;
			curtain = smoothstep(0.44, 0.62, broad + (fine - 0.5) * 0.30);
			curtain = mix(curtain, floor(curtain * 4.0) / 3.0, 0.5);
		}
		curtain *= (1.0 - smoothstep(0.04, 0.30, up)) * under * mix(0.86, 0.50, lee);
		c = mix(c, mix(soot * 1.5, sky_haze * mix(0.30, 0.75, lee), 0.40 + 0.3 * lee), clamp(curtain, 0.0, 1.0));
	}
	if (bolt.y > 0.01) {
		float x = atan(d.x, -d.z) - bolt.x;
		x -= TAU * round(x / TAU);
		c += vec3(0.42, 0.50, 0.66) * bolt.y * exp(-2.2 * length(vec2(x, (up - 0.22) * 1.6))) * (0.20 + 1.1 * rough * rough) * (0.5 + 0.5 * covered); // the cloud lights up from inside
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
	float hidden = 0.0; // by the cloud of a storm, right through. Then nothing behind it needs painting
	if (wall.x > 0.001 && wall.y < 0.0) {
		float a = dot(d.xz, storm_at.xy);
		hidden = min((a - wall.y * up) / sqrt(1.0 + wall.y * wall.y), (wall.z * up - a) / sqrt(1.0 + wall.z * wall.z));
	}
	if (cloud_grow.x > 0.001 && hidden < 0.12) {
		vec3 t = textureLod(clouds_evening, sky_spot(d, cloud_turn.x), soft).rgb;
		float edge = 1.03 - 0.53 * cloud_grow.x;
		t.r -= (1.0 - cloud_grow.x) * (1.0 - t.g) * 0.75; // a wide bank breaks up where it is thinnest first
		float a = smoothstep(edge - w, edge + w, t.r);
		cover = a;
		tone = t.g;
		line = mix(1.0, t.b, smoothstep(edge - 0.42, edge - 0.1, t.r));
		thick = t.r - edge;
	}
	if (cloud_grow.y > 0.001 && hidden < 0.12) {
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
	if (wall.x > 0.001) {
		c = sky_storm(d, c, soft, px);
	}
	if (soft < 1.0 && bolt.y > 0.01) {
		vec3 strike = sky_bolt(d, px);
		c += vec3(0.30, 0.36, 0.52) * strike.z * bolt.y;
		c = mix(c, vec3(0.004, 0.006, 0.016), strike.y * smoothstep(0.10, 0.30, bolt.y) * 0.9);
		c = mix(c, vec3(1.05, 1.06, 1.10), strike.x * smoothstep(0.06, 0.25, bolt.y));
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
