shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_disabled, shadows_disabled, ambient_light_disabled, fog_disabled, skip_vertex_transform;
// The sea. Colour in flat steps, pen strokes on the waves, white water where it meets anything solid.
// It works its own daylight and haze out, so that both are the same in every version. Only lamps come through light().

#include "waves.gdshaderinc"
#include "ink.gdshaderinc"
#include "sky_paint.gdshaderinc"
#include "wind.gdshaderinc"
#include "wreck_roof.gdshaderinc"

global uniform vec4 swimmers; // where the two players are, while they swim. body.gd says so
uniform sampler2D depth_picture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D strokes : filter_linear_mipmap_anisotropic, repeat_enable; // red: white strokes, green: ink, blue: height

uniform vec3 deep : source_color = vec3(0.020, 0.165, 0.215);
uniform vec3 middle : source_color = vec3(0.045, 0.310, 0.360);
uniform vec3 light_water : source_color = vec3(0.130, 0.520, 0.535);
uniform vec3 shallow : source_color = vec3(0.300, 0.780, 0.690);
uniform float sky_strength : hint_range(0.0, 1.0) = 0.55; // how much sky shows in the water
uniform vec3 foam : source_color = vec3(0.90, 0.94, 0.90);
uniform vec3 ink_colour : source_color = vec3(0.020, 0.055, 0.080);
uniform sampler2D stirred : filter_linear, repeat_enable, hint_default_black; // where something has stirred up the plankton. scripts/plankton.gd draws it
const float STIRRED = 128.0; // metres across that picture

// The ship's deck, so waves never poke up through the boards. scripts/deck.gd draws the picture: one pixel for each floor piece.
uniform mat4 ship_inverse;
uniform sampler2D ship_cells : filter_nearest, repeat_disable, hint_default_black;
const float CELL = 1.5; // metres along one side of a piece
const int CELLS = 32; // pixels across the picture. The mast is in the middle
const float UNDER = 0.17; // how far below the deck to hold the water

varying vec2 still; // where this bit of water sits when the sea is flat
varying vec3 spot;
varying float rise;
varying vec2 shelter; // how much of the waves reaches it, and how close to land it is. Worked out here once for many pixels
varying vec3 painted; // the water's own colour, for a lamp to shine on
varying vec3 ruffled; // which way it faces, small waves and all

// How far outside the deck this spot is, in metres. Nothing at all anywhere on it.
float off_deck(vec2 p) {
	vec2 at = p / CELL + float(CELLS / 2);
	ivec2 here = ivec2(floor(at));
	if (min(here.x, here.y) < 1 || max(here.x, here.y) > CELLS - 2) {
		return 9.0;
	}
	float nearest = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			ivec2 cell = here + ivec2(x, y);
			if (texelFetch(ship_cells, cell, 0).r > 0.5) {
				vec2 out_by = max(abs(at - vec2(cell) - 0.5) - 0.5, 0.0);
				nearest = min(nearest, length(out_by) * CELL);
			}
		}
	}
	return nearest;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	still = w.xz;
	float far = distance(w, CAMERA_POSITION_WORLD);
	shelter = vec2(sea_calm(still), sea_beach(still));
	vec3 n;
	vec3 m = sea_move_in(still, far, shelter.x, n);
	w += m;
	rise = m.y;
	vec3 s = (ship_inverse * vec4(w, 1.0)).xyz;
	if (s.y > -UNDER) {
		w.y -= (s.y + UNDER) * (1.0 - smoothstep(0.0, 0.7, off_deck(s.xz)));
	}
	spot = w;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = mat3(VIEW_MATRIX) * n;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

float bottom_distance(vec2 uv, mat4 inv) {
	float d = texture(depth_picture, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;
#endif
	return -(inv[2][2] * d + inv[3][2]) / (inv[2][3] * d + inv[3][3]);
}

// Strokes that keep about the same size on screen however far away the water is.
vec3 pen(vec2 p, float far) {
	float level = max(log2(far / 7.0), 0.0);
	float whole = floor(level);
	float s = 13.0 * exp2(whole);
	vec2 gx = dFdx(p), gy = dFdy(p);
	vec2 drift = vec2(0.92, 0.39) * TIME * 0.35;
	// each size is shifted by its own amount, the same one whether it is fading in or out
	vec3 a = textureGrad(strokes, (p + drift) / s + whole * 0.37, gx / s, gy / s).rgb;
	vec3 b = textureGrad(strokes, (p + drift) / (s * 2.0) + (whole + 1.0) * 0.37, gx / (s * 2.0), gy / (s * 2.0)).rgb;
	return mix(a, b, smoothstep(0.35, 0.65, level - whole));
}

// Is this an ordinary number? "Not a number" fails every comparison, so it fails this one too.
bool sound(float x) {
	return x > -1.0e6 && x < 1.0e6 && !isnan(x);
}

// What you see through this much water when your eyes are in it. scripts/weather.gd gives everything else the same haze.
vec3 under_haze(float eye) {
	return light_under * ink_deep(eye) * vec3(0.026, 0.092, 0.130);
}

// Rings where the drops land, drawn as broken arcs. Only close by. px is the size of a pixel in metres.
// x is the light side of a ring and y the dark side.
vec2 rain_rings(vec2 p, float wet, float far, float px) {
	vec2 both = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		float per = i == 0 ? 2.9 : 4.7; // cells to a metre
		vec2 at = p * per + vec2(float(i) * 17.3, float(i) * 5.1);
		vec2 cell = floor(at);
		float beat = TIME * 2.1 + sky_pick(vec3(cell, 1.0)).x * 9.0;
		vec3 pick = sky_pick(vec3(cell, floor(beat)));
		float age = fract(beat);
		vec2 to = fract(at) - 0.5 - (pick.xy - 0.5) * 0.5;
		float r = length(to);
		float w = 0.022 + px * per * 0.7;
		float size = age * (0.10 + 0.14 * pick.x);
		float arc = smoothstep(-0.75, -0.25, sin(atan(to.y, to.x) + pick.y * 20.0));
		float on = step(pick.z, wet * 0.75) * (1.0 - age) * arc * mix(1.0, 0.6 * 0.022 / w, foul.x); // in a storm the waves matter more
		both.x += on * (1.0 - smoothstep(0.0, w, abs(r - size)));
		both.y += on * (1.0 - smoothstep(0.0, w, abs(r - size + w * 1.5)));
	}
	return min(both, vec2(1.0)) * (1.0 - smoothstep(7.0, 17.0, far));
}

// Where the stirred water shines, 0 to 1. It curls like ink in a basin, and thins to threads as it goes out.
float curls(vec2 p, float s) {
	float t = TIME * 0.6;
	float a = p.x + 0.35 * sin(p.y * 2.3 + t) + 0.18 * sin(p.y * 5.1 + 1.3);
	float b = p.y + 0.35 * cos(p.x * 2.1 - t) + 0.18 * cos(p.x * 4.7);
	float f = 0.5 + 0.25 * sin(a * 4.2 + 1.1 * sin(b * 3.1)) + 0.25 * sin(b * 4.7 + 1.3 * sin(a * 2.5));
	return 1.0 - smoothstep(0.25, 0.55, abs(fract(f * 2.2 + s * 1.4) - 0.5) * 2.0);
}

// Cold light, in three flat tones over a soft bloom.
vec3 plankton(float e) {
	return vec3(0.000, 0.022, 0.060) * smoothstep(0.0, 0.30, e) + vec3(0.000, 0.045, 0.090) * smoothstep(0.12, 0.17, e) + vec3(0.000, 0.190, 0.260) * smoothstep(0.36, 0.42, e) + vec3(0.200, 0.620, 0.500) * smoothstep(0.78, 0.86, e);
}

#ifdef SCREEN_COLOURS
vec3 on_screen(vec3 x) {
	return mix(1.055 * pow(max(x, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, x * 12.92, step(x, vec3(0.0031308)));
}
#endif

void fragment() {
	// At the very edge of the sheet a pixel can be measured just past the end, where distance means nothing.
	float far = length(VERTEX);
	bool lost = !(far < 5900.0) || VERTEX.z > -0.01;
	far = lost ? 4000.0 : far;
	vec2 p = lost ? vec2(0.0) : still;
	vec3 to_eye = lost ? vec3(0.0, 0.001, 1.0) : normalize(CAMERA_POSITION_WORLD - spot);
	float lift = lost ? 0.0 : rise;
	float calm = lost ? 1.0 : clamp(shelter.x, 0.0, 1.0);
	float beach = lost ? 0.0 : clamp(shelter.y, 0.0, 1.0); // thinner lines out at sea

	vec3 n;
	sea_move_in(p, far * 0.7, calm, n);
	vec3 marks = pen(p, far);
	float facing = clamp(dot(n, to_eye), 0.0, 1.0);
	float wob = marks.b - 0.5;
	vec3 day = ink_day(vec3(0.0, 1.0, 0.0), 1.0, vec3(0.0), 0.62);
	vec3 c;

	if (!FRONT_FACING) {
		// looking up from below
		float t = ink_steps(clamp(0.45 + lift * 0.25 + wob * 0.7, 0.0, 0.999), 4.0);
		c = mix(paint_in(middle), paint_in(shallow), t);
		c = mix(c, paint_in(foam), marks.r * 0.8);
		c = mix(c, paint_in(ink_colour), marks.g * 0.35);
		c *= 0.9 * light_under / vec3(0.090, 0.430, 0.456);
		c = mix(under_haze(CAMERA_POSITION_WORLD.y), c, exp(-far * 0.055));
		painted = c * 0.2;
		ALPHA = 0.93;
	} else {
		float water = max(-VERTEX.z, 0.01);
		float behind = bottom_distance(SCREEN_UV, INV_PROJECTION_MATRIX);
		float through = max(behind - water, 0.0) * far / water; // metres of water you are looking through
		through = lost || !sound(through) ? 50.0 : through;
		float down = through * clamp(to_eye.y, 0.03, 1.0); // and straight down
		// at the rim of a leaf or a rope the depth belongs to the thing in front, so there is no shore here
		down = lost || !sound(down) || behind < water * 0.985 ? 50.0 : down;

		// body colour, in steps with painted edges
		// Gusts run over it as darker, ruffled patches, and rain takes the shine off it.
		float puff = gust(p) * (1.0 - smoothstep(150.0, 700.0, far));
		float wet = rain_at(p);
		vec2 from = mix(-sun_direction.xz, storm_at.xy, foul.x); // in a storm the light comes in under the far edge of the cloud
		float tone = 0.40 + lift * mix(0.24, 0.08, foul.y) + wob * 0.75 - dot(n.xz, from) * mix(0.9, 1.5, foul.x) - 0.15 * puff;
		tone = ink_steps(clamp(tone, 0.0, 0.999), 5.0);
		vec3 pen_ink = paint_in(ink_colour) * day;
		c = tone < 0.5 ? mix(paint_in(deep), paint_in(middle), tone * 2.0) : mix(paint_in(middle), paint_in(light_water), tone * 2.0 - 1.0);
		c *= sea_tint;
		float shoal = 1.0 - smoothstep(0.2, 5.5, max(down, through * 0.16) + wob * 1.5);
		c = mix(c, paint_in(shallow) * sea_shoal * (0.74 + 0.42 * tone), ink_steps(clamp(shoal, 0.0, 0.999), 5.0));
		c *= 1.0 + 1.5 * foul.x * smoothstep(0.50, 0.95, tone); // one flank of a wave has all the light there is
		painted = c;
		c *= day;
		float steep = length(n.xz);
		if (foul.y > 0.02) {
			// what light there is comes through the thin top of a wave, and that glows green
			float thin = smoothstep(0.30, 1.0, lift / mix(0.9, 2.5, foul.y) + wob * 0.55) * smoothstep(0.10, 0.34, steep);
			thin = ink_steps(clamp(thin, 0.0, 0.999), 4.0) * foul.y * (1.0 - smoothstep(90.0, 260.0, far));
			c += (light_above * 0.9 + sky_low * 0.30) * vec3(0.045, 0.52, 0.34) * thin;
		}

		// sky in the water, stronger towards the horizon
		vec3 r = reflect(-to_eye, normalize(n + vec3(wob * 0.5, 0.0, wob * 0.3) * (1.0 + 0.8 * puff)));
		r.y = abs(r.y);
		if (foul.y > 0.02) { // a rough sea throws back the black of the cloud, and only its flanks the light under it
			r = normalize(r + vec3(0.0, 0.24 * foul.y * (0.4 + 0.6 * smoothstep(10.0, 90.0, far)), 0.0));
		}
		vec3 above = vec3(0.0);
		if (cloud_grow.w < 0.995) {
			above = sky_now(r, 5.5, 1.0);
		}
		if (cloud_grow.w > 0.0) {
			above = mix(above, sky_first(r, 5.5), cloud_grow.w);
		}
		vec3 mirror = mix(above, dot(above, vec3(0.30, 0.55, 0.15)) * vec3(0.42, 0.98, 1.02), sea_mirror.a) * sea_mirror.rgb;
		float edge = pow(clamp(1.0 - facing, 0.0, 1.0), 4.0);
		c = mix(c, mirror, ink_steps(clamp(edge * 0.95 + 0.04 + wob * 0.12, 0.0, 0.999), 6.0) * sky_strength);

		// the path of the sun or the moon, broken into strokes
		float path = pow(max(dot(r, sun_direction), 0.0), 26.0);
		float glint = smoothstep(0.52, 0.60, path * (0.85 - 0.34 * night.x) + wob * 0.9 + marks.r * 0.25) * sea_glint.a;
		c = mix(c, sea_glint.rgb, glint * 0.85);

		// pen strokes, then white water
		c = mix(c, pen_ink, marks.g * min(mix(0.45, 0.80, calm) + 0.25 * puff, 1.0) * (1.0 - glint) * (1.0 - 0.6 * shoal));
		float white = marks.r * mix(0.30, 1.0, smoothstep(-0.25, 0.45, lift)) * mix(0.45, 1.0, calm);
		if (foul.y > 0.02) {
			// foam, torn into long streaks along the wind, and white where a crest breaks
			vec2 along = normalize(wind.xy + vec2(0.0001));
			vec2 s = vec2(dot(p - wind.zw * 0.16, along), dot(p, vec2(-along.y, along.x)));
			// so far drawn out that the graphics card would look at it sixteen times over, so say how blurred it has to be
			float grain = log2(max(sqrt(length(dFdx(p)) * length(dFdy(p))), 0.0001) * 1024.0);
			vec3 torn = textureLod(strokes, s * vec2(0.0058, 0.105) + vec2(0.0, 0.011 * sin(s.x * 0.21)), clamp(grain - 5.0, 0.0, 7.0)).rgb;
			vec3 frayed = textureLod(strokes, s * vec2(0.026, 0.33) + vec2(0.37, 0.61), clamp(grain - 3.2, 0.0, 7.0)).rgb;
			float streak = smoothstep(0.42, 0.62, torn.r * 0.62 + frayed.r * 0.42 + (torn.b - 0.5) * 0.7 + lift * 0.030);
			white = max(white * mix(1.0, 0.55, foul.y), streak * 0.80 * foul.y);
			float top = lift + (torn.b - 0.5) * 1.7 + (frayed.b - 0.5) * 1.5 + steep * 1.2;
			float edge = mix(1.7, 1.18, foul.y);
			float soft = clamp(fwidth(top), 0.05, 0.5);
			float broken = smoothstep(edge - soft, edge + soft, top) * smoothstep(0.35, 0.8, foul.y);
			c = mix(c, pen_ink, (smoothstep(edge - 0.32 - soft, edge - 0.20 + soft, top) - broken) * 0.55 * smoothstep(0.35, 0.8, foul.y));
			white = max(white, broken * mix(0.72, 1.0, step(0.40, frayed.b)));
		}
		if (wet > 0.01) {
			// the shine goes, and further off the rings run together into a hiss
			c = mix(c, light_above * vec3(0.55, 0.66, 0.68), wet * (0.22 + 0.25 * smoothstep(10.0, 60.0, far)) * (1.0 - 0.85 * foul.x));
			float px = max(length(dFdx(p)), length(dFdy(p)));
			vec2 rings = far < 17.0 ? rain_rings(p, wet, far, min(px, 0.2)) : vec2(0.0); // there are none further off
			c = mix(c, pen_ink, rings.y * 0.35);
			white = max(white * (1.0 - 0.5 * wet), rings.x * 0.62);
			float hiss = textureLod(strokes, p * vec2(0.31, 0.37) + floor(TIME * 11.0) * vec2(0.37, 0.61), clamp(log2(px * 320.0), 0.0, 6.0)).r;
			white = max(white, smoothstep(0.35, 0.8, hiss) * wet * 0.5 * (1.0 - 0.72 * foul.x) * smoothstep(5.0, 16.0, far) * (1.0 - smoothstep(70.0, 220.0, far)));
		}

		// White water where the sea meets something. Work out how far off the edge is along the surface,
		// not just how deep it is, or a gentle beach would be white for metres.
		vec2 px = dFdx(p), py = dFdy(p);
		float dx = dFdx(down), dy = dFdy(down);
		float area = px.x * py.y - px.y * py.x;
		vec2 fall = abs(area) > 1e-9 ? vec2(dx * py.y - dy * px.y, dy * px.x - dx * py.x) / area : vec2(1.0);
		float shore = down / clamp(length(fall), 0.10, 1.2);
		shore = sound(shore) ? shore : 50.0;
		float lap = mix(0.10, 0.30, beach) + mix(0.03, 0.14, beach) * sin(TIME * 1.1 + p.x * 0.6 + p.y * 0.4) + wob * mix(0.16, 0.55, beach);
		float soft = clamp(fwidth(shore), 0.02, 0.25);
		float rim = 1.0 - smoothstep(lap - soft, lap + soft, shore);
		float next = lap + 0.75 + 0.30 * sin(TIME * 0.6 + p.x * 0.5);
		float second = (1.0 - smoothstep(0.03, 0.10 + soft, abs(shore - next))) * step(0.46, marks.b) * beach;
		float outline = (1.0 - smoothstep(0.01, 0.05 + soft, abs(shore - lap - 0.05))) * 0.6;
		float close = (1.0 - smoothstep(0.7, 1.4, down)); // only in the shallows
		close *= smoothstep(0.55, 0.95, min(distance(p, swimmers.xy), distance(p, swimmers.zw))); // a swimmer's chest is no beach
		c = mix(c, pen_ink, outline * close);
		white = max(white, max(rim, second * 0.85) * close);
		c = mix(c, paint_in(foam) * day * (1.0 + 1.9 * foul.y * (1.0 - 0.5 * night.x)), clamp(white, 0.0, 1.0));
		if (night.y > 0.01) {
			// the shore break lights up each time it runs in, and so does the water round anything that drifts
			float surf = max(rim, second * 0.8) * close * mix(0.75, 0.35 + 0.75 * smoothstep(-0.5, 0.9, sin(TIME * 1.1 + p.x * 0.6 + p.y * 0.4)), beach);
			float s = textureLod(stirred, p / STIRRED, 0.0).r * (1.0 - smoothstep(55.0, 95.0, far));
			float e = surf * (0.85 + 0.6 * wob);
			float spark = 0.0;
			if (s > 0.01) {
				e += s * (0.45 + 0.95 * mix(curls(p, s), 0.45, smoothstep(12.0, 36.0, far)) + 0.5 * wob + 0.6 * marks.r);
				vec3 pick = sky_pick(vec3(floor(p * 7.0), 5.0)); // sparks, plainest round the edge
				spark = step(length(fract(p * 7.0) - 0.5 - (pick.xy - 0.5) * 0.6), 0.04 + 0.10 * pick.z * pick.z) * step(0.55, fract(pick.z * 5.7 + TIME * 0.35)) * smoothstep(0.02, 0.12, s) * (1.0 - smoothstep(7.0, 16.0, far));
			}
			c += (plankton(e) + vec3(0.10, 0.52, 0.46) * spark) * night.y;
			white = max(white, clamp(e, 0.0, 1.0));
		}

		// a pen line along the top of a wave that hides the water behind it
		float crest = (1.0 - smoothstep(0.03, 0.075, facing)) * (1.0 - smoothstep(60.0, 220.0, far)) * smoothstep(2.0, 5.0, far);
		c = mix(c, pen_ink, crest * 0.8);

		// distance
		float raining = rain_at(CAMERA_POSITION_WORLD.xz);
		float air = 1.0 - exp(-far * (0.0009 * (1.0 - 0.6 * wall.w * (1.0 - raining)) + 0.0060 * raining * (1.0 - 0.75 * foul.x) + foul.z));
		above = mix(above, sky_haze, raining * (1.0 - 0.75 * foul.x));
		above = mix(above, sky_haze * 0.34 + above * 0.3, foul.x); // dark to the very edge, so that it stands out against the light behind it
#ifdef SCREEN_COLOURS
		vec3 soft_haze = paint_in(on_screen(c * (1.0 - air)) + on_screen(sky_haze * air)); // the way evenings have always looked here
		c = mix(mix(c, above, air), soft_haze, flat_light);
#else
		c = mix(c, mix(above, sky_haze, 0.15), air);
#endif
		float clear = 1.0 - smoothstep(0.0, 4.2, max(down, through * 0.22) + wob * 0.8);
		float cover = max(1.0 - 0.70 * clear, max(white, outline * close));
		ALPHA = sound(cover) ? clamp(cover, 0.0, 1.0) : 1.0;
	}
	c = sound(c.r) && sound(c.g) && sound(c.b) ? c : paint_in(middle) * day;
	c *= 1.0 - 0.88 * wreck_roof(spot); // it is dark inside the wreck
	ALBEDO = vec3(1.0); // light() works in finished colours
	EMISSION = paint_out(c);
	n = sound(n.x + n.y + n.z) ? n : vec3(0.0, 1.0, 0.0);
	ruffled = normalize(mat3(VIEW_MATRIX) * normalize(n + vec3(wob * 0.8, 0.0, wob * 0.55)));
	NORMAL = normalize(mat3(VIEW_MATRIX) * mix(vec3(0.0, 1.0, 0.0), n, 0.5));
	ROUGHNESS = 1.0;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		// a pool of light, and the lamp itself in the water, broken into strokes like the sun
		float glint = smoothstep(0.80, 0.90, dot(reflect(-VIEW, ruffled), LIGHT));
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * (painted * 0.5 + glint * 0.35 * night.x);
	}
}
