shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Finishes an icon: shrinks the big picture smoothly and puts a bold ink line round the whole shape,
// with a thin edge of paper outside that so it shows up on a dark background.

uniform sampler2D picture : filter_linear, repeat_disable;
uniform float line = 0.030; // see make_icons.gd
uniform float edge = 0.016;
uniform vec3 ink = vec3(0.035, 0.040, 0.055);
uniform vec3 paper = vec3(0.94, 0.91, 0.82);

float reach(vec2 at, float far) {
	float near = texture(picture, at).a;
	for (int k = 0; k < 28; k++) {
		float a = float(k) * TAU / 28.0;
		near = max(near, texture(picture, at + vec2(cos(a), sin(a)) * far).a);
	}
	return near;
}

void fragment() {
	vec4 c = vec4(0.0);
	float inked = 0.0;
	float whole = 0.0;
	vec2 px = fwidth(UV);
	for (int x = 0; x < 4; x++) {
		for (int y = 0; y < 4; y++) {
			vec2 at = UV + (vec2(float(x), float(y)) - 1.5) * 0.25 * px;
			c += texture(picture, at);
			float dark = reach(at, line);
			inked += dark / 16.0;
			whole += max(dark, reach(at, line + edge)) / 16.0;
		}
	}
	c /= 16.0;
	inked = max(inked, c.a);
	whole = max(whole, inked);
	COLOR = vec4((c.rgb + ink * (inked - c.a) + paper * (whole - inked)) / max(whole, 0.001), whole);
}
