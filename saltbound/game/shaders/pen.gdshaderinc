// The pen itself. outline.gdshader and outline_leaves.gdshader both use it.
// It only inks the nearer side of an edge, so water and sky behind something never cover its line.

uniform sampler2D depth_picture : hint_depth_texture, repeat_disable, filter_nearest;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
uniform sampler2D normal_picture : hint_normal_roughness_texture, repeat_disable, filter_nearest;
#endif
uniform vec3 ink : source_color = vec3(0.035, 0.035, 0.05);
uniform float strength : hint_range(0.0, 1.0) = 0.95;
uniform float width = 1.6; // in pixels on a 1080 line screen, up close
uniform float part = 1.0; // how much of the height of the screen this picture has. Half, with one player above the other
uniform float fade_start = 60.0;
uniform float fade_end = 260.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// One over the distance. On a flat surface this changes evenly across the screen, so flat things never get lines.
float nearness(vec2 uv, mat4 inv) {
	float d = texture(depth_picture, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;
#endif
	return -(inv[2][3] * d + inv[3][3]) / (inv[2][2] * d + inv[3][2]);
}

float pair(float c, float a, float b, float low, float high, float spare) {
	float da = (c - a) / c, db = (c - b) / c;
	float line = smoothstep(low, high, da + db);
	float thin = smoothstep(low, high, min(da, db)); // leaves and ropes: a full line would swallow them
	return line * (1.0 - spare * thin);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float scale = max(VIEWPORT_SIZE.y / part / 1080.0, 0.6);
	float c = nearness(SCREEN_UV, INV_PROJECTION_MATRIX);
	float far = 1.0 / max(c, 0.00001);
	float r = scale * width * mix(1.55, 0.8, smoothstep(1.5, 22.0, far));
	vec2 dx = vec2(px.x * r, 0.0), dy = vec2(0.0, px.y * r);
	vec2 da = (dx + dy) * 0.707, db = (dx - dy) * 0.707;
	float low = 0.030, high = 0.075;
	float spare = mix(0.70, 1.0, smoothstep(5.0, 18.0, far));
	float e = pair(c, nearness(SCREEN_UV - dx, INV_PROJECTION_MATRIX), nearness(SCREEN_UV + dx, INV_PROJECTION_MATRIX), low, high, spare);
	e = max(e, pair(c, nearness(SCREEN_UV - dy, INV_PROJECTION_MATRIX), nearness(SCREEN_UV + dy, INV_PROJECTION_MATRIX), low, high, spare));
	e = max(e, pair(c, nearness(SCREEN_UV - da, INV_PROJECTION_MATRIX), nearness(SCREEN_UV + da, INV_PROJECTION_MATRIX), low, high, spare));
	e = max(e, pair(c, nearness(SCREEN_UV - db, INV_PROJECTION_MATRIX), nearness(SCREEN_UV + db, INV_PROJECTION_MATRIX), low, high, spare));
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	// folds and corners
	vec3 n = texture(normal_picture, SCREEN_UV).xyz * 2.0 - 1.0;
	vec3 n1 = texture(normal_picture, SCREEN_UV + dx * 0.8).xyz * 2.0 - 1.0;
	vec3 n2 = texture(normal_picture, SCREEN_UV + dy * 0.8).xyz * 2.0 - 1.0;
	float fold = max(1.0 - dot(normalize(n), normalize(n1)), 1.0 - dot(normalize(n), normalize(n2)));
	e = max(e, 0.75 * smoothstep(0.22, 0.45, fold) * (1.0 - smoothstep(14.0, 34.0, far)));
	// leaves mark themselves with a middling roughness, so the pen can go easy on them further off
	float leaf = 1.0 - smoothstep(0.05, 0.15, abs(texture(normal_picture, SCREEN_UV).w - 0.5));
	e *= 1.0 - leaf * 0.8 * smoothstep(5.0, 22.0, far);
#endif
#ifdef ONLY_LEAVES
	e *= 1.0 - 0.8 * smoothstep(5.0, 22.0, far);
#endif
	e *= 1.0 - 0.85 * smoothstep(fade_start, fade_end, far);
	e *= step(far, 3000.0);
	ALBEDO = ink;
	ALPHA = e > 0.0 && e <= 1.0 ? e * strength : 0.0;
}
