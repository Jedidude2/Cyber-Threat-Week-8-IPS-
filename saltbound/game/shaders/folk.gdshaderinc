// What is on somebody in the town: the colours in the mesh, over a picture of skin, clothes or gear, or over plain cloth with a
// pattern. Faces can shut their eyes and open their mouth here, and get lines when they are old.
//
// COLOR: the colour, and in its last part which picture is under it (0 skin, 1 clothes, 2 gear, 3 plain cloth).
// UV2: the pattern on the cloth, or for whoever came later which of their own colours it is, and how lined or freckled a face is.

uniform sampler2D skin_picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear_picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gear_picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 eyes_at = vec3(0.2863, 0.3539, 0.2109); // on the picture of skin: both u, and v
uniform vec2 mouth_at = vec2(0.3201, 0.3546);
uniform vec3 own_skin : source_color = vec3(0.8, 0.6, 0.45); // for somebody who came later
uniform vec3 own_hair : source_color = vec3(0.2, 0.15, 0.1);
uniform vec3 own_shirt : source_color = vec3(0.5);
uniform vec3 own_leather : source_color = vec3(0.4, 0.3, 0.2);
uniform vec3 own_trousers : source_color = vec3(0.3);
instance uniform vec4 mood = vec4(0.0); // eyes shut, mouth open, and how much of a smile

float folk_luck(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233))) * 43758.5453);
}

// How near this is to a stroke from a to b, 1 on it and 0 beside it.
float folk_stroke(vec2 at, vec2 a, vec2 b, float thick) {
	vec2 way = b - a;
	float along = clamp(dot(at - a, way) / dot(way, way), 0.0, 1.0);
	return 1.0 - smoothstep(thick * 0.55, thick, length(at - a - way * along) / (0.35 + 0.65 * sin(3.1416 * clamp(along, 0.06, 0.94))));
}

vec3 folk_face(vec2 uv, float mark, vec3 c) {
	vec2 nose = vec2((eyes_at.x + eyes_at.y) * 0.5, eyes_at.z);
	vec2 at = vec2(abs(uv.x - nose.x), uv.y - nose.y); // both halves of a face are the same
	float old = mark <= 1.0 ? mark : 0.0;
	float lines = 0.0;
	if (old > 0.05) {
		float wave = 0.0022 * sin(uv.x * 95.0);
		float across = 1.0 - smoothstep(0.030, 0.050, at.x);
		for (int i = 0; i < 3; i++) {
			lines = max(lines, across * step(float(i) * 0.28, old) * (1.0 - smoothstep(0.0009, 0.0019, abs(at.y + 0.056 + float(i) * 0.012 + wave))));
		}
		lines = max(lines, folk_stroke(at, vec2(0.049, -0.004), vec2(0.064, -0.012), 0.0017) * step(0.3, old)); // at the corners of the eyes
		lines = max(lines, folk_stroke(at, vec2(0.050, 0.001), vec2(0.067, 0.001), 0.0017) * step(0.3, old));
		lines = max(lines, folk_stroke(at, vec2(0.049, 0.006), vec2(0.063, 0.013), 0.0017) * step(0.6, old));
		lines = max(lines, folk_stroke(at, vec2(0.026, 0.078), vec2(0.037, 0.122), 0.0025) * step(0.4, old)); // from the nose down past the mouth
		lines = max(lines, folk_stroke(at, vec2(0.022, 0.017), vec2(0.044, 0.020), 0.0020) * step(0.5, old)); // under the eyes
		lines = max(lines, folk_stroke(at, vec2(0.031, 0.150), vec2(0.034, 0.170), 0.0020) * step(0.8, old));
		c *= mix(vec3(1.0), vec3(0.34, 0.20, 0.18), lines * 0.75 * old);
		if (old > 0.7) { // eyebrows go grey
			float brow = (1.0 - smoothstep(0.040, 0.050, at.x)) * smoothstep(-0.054, -0.048, at.y) * (1.0 - smoothstep(-0.026, -0.020, at.y));
			c = mix(c, vec3(0.62, 0.60, 0.57), brow * (1.0 - smoothstep(0.10, 0.34, c.r)) * 0.85);
		}
	} else if (mark > 1.0) { // freckles
		vec2 cell = floor(uv * 230.0);
		vec2 off = fract(uv * 230.0) - 0.5 - (vec2(folk_luck(cell), folk_luck(cell + 7.0)) - 0.5) * 0.5;
		float here = (1.0 - smoothstep(0.045, 0.062, at.x)) * smoothstep(0.012, 0.028, at.y) * (1.0 - smoothstep(0.060, 0.085, at.y));
		c *= mix(vec3(1.0), vec3(0.62, 0.40, 0.30), here * step(0.62, folk_luck(cell + 3.0)) * (1.0 - smoothstep(0.16, 0.30, length(off))) * (mark - 1.0));
	}
	// eyelids come down, with their edge inked
	vec2 eye = vec2(at.x - (eyes_at.y - eyes_at.x) * 0.5, at.y) / vec2(0.0138, 0.0104);
	float round_eye = dot(eye, eye);
	if (round_eye < 1.25 && mood.x > 0.02) {
		float edge = mix(-1.15, 0.62, mood.x) - 0.22 * mood.x * eye.x * eye.x;
		vec3 lid = paint_in(texture(skin_picture, vec2(uv.x, eyes_at.z + 0.050)).rgb) * vec3(0.90, 0.80, 0.76);
		c = mix(c, lid, step(eye.y, edge));
		c *= 1.0 - 0.9 * (1.0 - smoothstep(0.10, 0.24, abs(eye.y - edge))) * step(abs(eye.x), 1.0);
	}
	// and the mouth opens round its own line
	vec2 lips = (uv - mouth_at) / vec2(0.0205, 0.0042 + 0.0150 * mood.y);
	lips.y -= 0.15 + mood.z * (0.55 - lips.x * lips.x) * 0.9;
	float gap = dot(lips, lips);
	if (mood.y > 0.03 && gap < 1.35) {
		vec3 inside = mix(vec3(0.10, 0.022, 0.022), vec3(0.78, 0.74, 0.68), step(lips.y, -0.38) * step(0.35, mood.y));
		c = mix(c, gap < 0.86 ? inside : vec3(0.035, 0.012, 0.012), 1.0 - smoothstep(1.05, 1.35, gap));
	}
	return c;
}

vec3 folk_paint(vec2 uv, vec2 more, vec4 dye, out float glow) {
	glow = 0.0;
	float kind = floor(dye.a * 3.0 + 0.5);
	float pattern = floor(more.x + 0.5);
	vec2 cloth_at = vec2(0.150, 0.425) + vec2(0.200, 0.110) * abs(fract(uv * 0.5) * 2.0 - 1.0);
	vec3 skin_here = paint_in(texture(skin_picture, uv).rgb);
	vec3 wear = paint_in(texture(wear_picture, kind > 2.5 ? cloth_at : uv).rgb);
	vec3 gear = paint_in(texture(gear_picture, uv).rgb);
	vec3 own = pow(max(dye.rgb, vec3(0.0)), vec3(2.2));
	if (pattern > 9.5) { // whoever came later has colours of their own
		own *= pattern < 10.5 ? paint_in(own_skin) : (pattern < 11.5 ? paint_in(own_hair) : (pattern < 12.5 ? paint_in(own_shirt) : (pattern < 13.5 ? paint_in(own_leather) : paint_in(own_trousers))));
	}
	if (kind < 0.5) {
		vec2 off = abs(uv - vec2((eyes_at.x + eyes_at.y) * 0.5, 0.25));
		return (off.x < 0.09 && off.y < 0.15 ? folk_face(uv, more.y, skin_here) : skin_here) * own;
	}
	if (kind < 1.5) {
		return wear * own;
	}
	if (kind < 2.5) {
		return gear * own;
	}
	vec3 c = mix(vec3(0.86), wear, 0.42) * own;
	float light = dot(own, vec3(0.3, 0.6, 0.1));
	if (pattern > 0.5 && pattern < 1.5) { // stripes
		vec3 other = light > 0.35 ? own * vec3(0.16, 0.20, 0.30) : mix(own, vec3(0.80, 0.74, 0.58), 0.72);
		c = mix(c, other * 0.9, smoothstep(0.46, 0.50, abs(fract(uv.y * 3.4) - 0.5) * 1.55));
	} else if (pattern > 1.5 && pattern < 2.5) { // flowers
		vec2 at = uv * 3.6;
		at.x += 0.5 * mod(floor(at.y), 2.0);
		vec2 cell = floor(at);
		vec2 off = fract(at) - 0.5 - (vec2(folk_luck(cell), folk_luck(cell + 5.0)) - 0.5) * 0.24;
		float r = length(off);
		float petal = 0.235 + 0.075 * cos(atan(off.y, off.x) * 5.0 + folk_luck(cell) * 6.0);
		c = mix(c, vec3(0.82, 0.76, 0.60), 1.0 - smoothstep(petal - 0.03, petal, r));
		c = mix(c, vec3(0.72, 0.36, 0.05), 1.0 - smoothstep(0.07, 0.10, r));
	} else if (pattern > 2.5 && pattern < 3.5) { // knitted
		vec2 at = fract(uv * vec2(15.0, 12.0));
		float v = fract(at.y + abs(at.x - 0.5) * 1.1);
		c *= 0.74 + 0.30 * smoothstep(0.0, 0.35, v) * (1.0 - smoothstep(0.42, 0.5, abs(at.x - 0.5)) * 0.5);
	} else if (pattern > 3.5 && pattern < 4.5) { // patches sewn together
		vec2 at = uv * 2.1;
		vec2 cell = floor(at);
		vec2 edge = min(fract(at), 1.0 - fract(at));
		c *= mix(vec3(0.75, 0.95, 1.45), vec3(1.5, 0.95, 0.62), folk_luck(cell)) * (0.65 + 0.7 * folk_luck(cell + 9.0));
		c *= 0.35 + 0.65 * smoothstep(0.02, 0.05, min(edge.x, edge.y));
	} else if (pattern > 4.5 && pattern < 5.5) { // a coarse weave
		c *= 0.80 + 0.20 * smoothstep(0.10, 0.22, abs(fract(uv.y * 9.0) - 0.5));
	} else if (pattern > 5.5 && pattern < 6.5) { // a net has more holes than string
		vec2 at = fract(vec2(uv.x + uv.y, uv.x - uv.y) * 3.0);
		vec2 edge = min(at, 1.0 - at);
		if (min(edge.x, edge.y) > 0.075) {
			discard;
		}
	} else if (pattern > 6.5 && pattern < 7.5) { // the glass of a lamp
		glow = 1.6;
	}
	return c;
}
