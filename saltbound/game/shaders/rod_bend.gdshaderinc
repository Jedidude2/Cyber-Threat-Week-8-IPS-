// Bends a fishing rod. It is straight up to the end of the handle and curves more and more towards the tip.
// scripts/rod_tool.gd works out the same curve to know where the tip is, so change both or neither.

const float BEND_FROM = -0.45; // tools/make_fishing.py has these two as well
const float LONG = 1.65;
const float MORE = 1.7; // how much of the bend is out near the tip

instance uniform vec4 pull = vec4(0.0); // which way the tip is pulled, x and y, times how far it turns in radians

void bend_it(inout vec3 p, inout vec3 n) {
	float e = clamp((BEND_FROM - p.z) / LONG, 0.0, 1.05);
	float most = length(pull.xy);
	if (e <= 0.0 || most < 0.0005) {
		return;
	}
	vec3 way = vec3(pull.xy / most, 0.0);
	vec3 side = vec3(-way.y, way.x, 0.0);
	vec3 middle = vec3(0.0, 0.0, BEND_FROM);
	float bit = e / 8.0;
	for (int i = 0; i < 8; i++) {
		float a = most * pow((float(i) + 0.5) * bit, MORE);
		middle += (way * sin(a) - vec3(0.0, 0.0, cos(a))) * bit * LONG;
	}
	float a = most * pow(e, MORE);
	vec3 over = way * cos(a) + vec3(0.0, 0.0, sin(a)); // what used to face the pull
	vec3 along = way * sin(a) - vec3(0.0, 0.0, cos(a));
	p = middle + over * dot(p.xy, way.xy) + side * dot(p.xy, side.xy);
	n = over * dot(n.xy, way.xy) + side * dot(n.xy, side.xy) - along * n.z;
}
