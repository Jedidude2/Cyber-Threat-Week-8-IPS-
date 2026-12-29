shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_disabled, shadows_disabled, ambient_light_disabled, skip_vertex_transform;
// The sea. Colour in flat steps, pen strokes on the waves, white water where it meets anything solid.

#include "waves.gdshaderinc"
#include "ink.gdshaderinc"

uniform sampler2D depth_picture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D strokes : filter_linear_mipmap_anisotropic, repeat_enable; // red: white strokes, green: ink, blue: height
uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
uniform float sky_turn = 0.0;
uniform float sky_brightness = 1.0;

uniform vec3 deep : source_color = vec3(0.020, 0.165, 0.215);
uniform vec3 middle : source_color = vec3(0.045, 0.310, 0.360);
uniform vec3 light_water : source_color = vec3(0.130, 0.520, 0.535);
uniform vec3 shallow : source_color = vec3(0.300, 0.780, 0.690);
uniform float sky_strength : hint_range(0.0, 1.0) = 0.55; // how much sky shows in the water
uniform float sky_teal : hint_range(0.0, 1.0) = 0.45; // how far that sky is pulled towards sea green
uniform vec3 foam : source_color = vec3(0.90, 0.94, 0.90);
uniform vec3 ink_colour : source_color = vec3(0.020, 0.055, 0.080);
uniform vec3 sun_colour : source_color = vec3(1.0, 0.78, 0.45);

// The ship's deck, so waves never poke up through the boards. scripts/deck.gd draws the picture: one pixel for each floor piece.
uniform mat4 ship_inverse;
uniform sampler2D ship_cells : filter_nearest, repeat_disable, hint_default_black;
const float CELL = 1.5; // metres along one side of a piece
const int CELLS = 32; // pixels across the picture. The mast is in the middle
const float UNDER = 0.17; // how far below the deck to hold the water

varying vec2 still; // where this bit of water sits when the sea is flat
varying vec3 spot;
varying float rise;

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
	vec3 n;
	vec3 m = sea_move(still, far, n);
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

void fragment() {
	// At the very edge of the sheet a pixel can be measured just past the end, where distance means nothing.
	float far = length(VERTEX);
	bool lost = !(far < 5900.0) || VERTEX.z > -0.01;
	far = lost ? 4000.0 : far;
	vec2 p = lost ? vec2(0.0) : still;
	vec3 to_eye = lost ? vec3(0.0, 0.001, 1.0) : normalize(CAMERA_POSITION_WORLD - spot);
	float lift = lost ? 0.0 : rise;

	vec3 n;
	sea_move(p, far * 0.7, n);
	vec3 marks = pen(p, far);
	float facing = clamp(dot(n, to_eye), 0.0, 1.0);
	float wob = marks.b - 0.5;
	vec3 c;

	if (!FRONT_FACING) {
		// looking up from below
		float t = ink_steps(clamp(0.45 + lift * 0.25 + wob * 0.7, 0.0, 0.999), 4.0);
		c = mix(paint_in(middle), paint_in(shallow), t);
		c = mix(c, paint_in(foam), marks.r * 0.8);
		c = mix(c, paint_in(ink_colour), marks.g * 0.35);
		ALBEDO = vec3(0.0);
		EMISSION = paint_out(c * 0.9);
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
		float tone = 0.40 + lift * 0.24 + wob * 0.75 - dot(n.xz, -sun_direction.xz) * 0.9;
		tone = ink_steps(clamp(tone, 0.0, 0.999), 5.0);
		vec3 pen_ink = paint_in(ink_colour);
		c = tone < 0.5 ? mix(paint_in(deep), paint_in(middle), tone * 2.0) : mix(paint_in(middle), paint_in(light_water), tone * 2.0 - 1.0);
		float shoal = 1.0 - smoothstep(0.2, 5.5, max(down, through * 0.16) + wob * 1.5);
		c = mix(c, paint_in(shallow) * (0.74 + 0.42 * tone), ink_steps(clamp(shoal, 0.0, 0.999), 5.0));

		// sky in the water, stronger towards the horizon
		vec3 r = reflect(-to_eye, normalize(n + vec3(wob * 0.5, 0.0, wob * 0.3)));
		r.y = abs(r.y);
		vec2 sky_uv = vec2(atan(r.x, -r.z) / TAU + sky_turn, clamp(1.0 - asin(clamp(r.y, 0.0, 1.0)) / (PI * 0.5), 0.02, 0.98));
		vec3 above = paint_in(textureLod(sky, sky_uv, 5.5).rgb) * sky_brightness;
		above = mix(above, dot(above, vec3(0.30, 0.55, 0.15)) * vec3(0.42, 0.98, 1.02), sky_teal);
		float edge = pow(1.0 - facing, 4.0);
		c = mix(c, above, ink_steps(clamp(edge * 0.95 + 0.04 + wob * 0.12, 0.0, 0.999), 6.0) * sky_strength);

		// the sun's path, broken into strokes
		float path = pow(max(dot(r, sun_direction), 0.0), 26.0);
		float glint = smoothstep(0.52, 0.60, path * 0.85 + wob * 0.9 + marks.r * 0.25);
		c = mix(c, paint_in(sun_colour) * 1.2, glint * 0.85);

		// pen strokes, then white water
		float calm = sea_calm(p);
		c = mix(c, pen_ink, marks.g * mix(0.45, 0.80, calm) * (1.0 - glint) * (1.0 - 0.6 * shoal));
		float white = marks.r * mix(0.30, 1.0, smoothstep(-0.25, 0.45, lift)) * mix(0.45, 1.0, calm);

		// White water where the sea meets something. Work out how far off the edge is along the surface,
		// not just how deep it is, or a gentle beach would be white for metres.
		vec2 px = dFdx(p), py = dFdy(p);
		float dx = dFdx(down), dy = dFdy(down);
		float area = px.x * py.y - px.y * py.x;
		vec2 fall = abs(area) > 1e-9 ? vec2(dx * py.y - dy * px.y, dy * px.x - dx * py.x) / area : vec2(1.0);
		float shore = down / clamp(length(fall), 0.10, 1.2);
		shore = sound(shore) ? shore : 50.0;
		float beach = 1.0 - smoothstep(sea_shelter.z + 8.0, sea_shelter.z + 18.0, distance(p, sea_shelter.xy)); // thinner lines out at sea
		float lap = mix(0.10, 0.30, beach) + mix(0.03, 0.14, beach) * sin(TIME * 1.1 + p.x * 0.6 + p.y * 0.4) + wob * mix(0.16, 0.55, beach);
		float soft = clamp(fwidth(shore), 0.02, 0.25);
		float rim = 1.0 - smoothstep(lap - soft, lap + soft, shore);
		float next = lap + 0.75 + 0.30 * sin(TIME * 0.6 + p.x * 0.5);
		float second = (1.0 - smoothstep(0.03, 0.10 + soft, abs(shore - next))) * step(0.46, marks.b) * beach;
		float outline = (1.0 - smoothstep(0.01, 0.05 + soft, abs(shore - lap - 0.05))) * 0.6;
		float close = (1.0 - smoothstep(0.7, 1.4, down)); // only in the shallows
		c = mix(c, pen_ink, outline * close);
		white = max(white, max(rim, second * 0.85) * close);
		c = mix(c, paint_in(foam), clamp(white, 0.0, 1.0));

		// a pen line along the top of a wave that hides the water behind it
		float crest = (1.0 - smoothstep(0.03, 0.075, facing)) * (1.0 - smoothstep(60.0, 220.0, far)) * smoothstep(2.0, 5.0, far);
		c = mix(c, pen_ink, crest * 0.8);

		c = sound(c.r) && sound(c.g) && sound(c.b) ? c : paint_in(middle);
		ALBEDO = paint_out(c);
		float clear = 1.0 - smoothstep(0.0, 4.2, max(down, through * 0.22) + wob * 0.8);
		float cover = max(1.0 - 0.70 * clear, max(white, outline * close));
		ALPHA = sound(cover) ? clamp(cover, 0.0, 1.0) : 1.0;
	}
	n = sound(n.x + n.y + n.z) ? n : vec3(0.0, 1.0, 0.0);
	NORMAL = normalize(mat3(VIEW_MATRIX) * mix(vec3(0.0, 1.0, 0.0), n, 0.5));
	ROUGHNESS = 1.0;
}

void light() {
	// Water keeps its painted colour. Light only tints it, so it never turns to plastic.
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ink_day(vec3(0.0, 1.0, 0.0), 1.0, LIGHT_COLOR, 0.62);
	} else {
		DIFFUSE_LIGHT += ink_lamp(LIGHT_COLOR, 0.5 * ATTENUATION);
	}
}
