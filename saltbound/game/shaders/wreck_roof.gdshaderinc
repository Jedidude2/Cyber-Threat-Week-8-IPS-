// Is this bit of sea inside the shipwreck? Written by tools/make_wreck.py, so don't change it here.

float wreck_roof(vec3 at) {
	if (abs(at.x - 150.0) > 45.0 || abs(at.z + 78.0) > 45.0) {
		return 0.0;
	}
	float in_here = 0.0;
	vec3 p;
	p = (mat4(vec4(0.713760, -0.193799, 0.673045, 0.000000), vec4(0.207524, 0.976323, 0.061049, 0.000000), vec4(-0.668940, 0.096099, 0.737078, 0.000000), vec4(-158.949348, 46.639013, -78.421720, 1.000000)) * vec4(at, 1.0)).xyz;
	in_here = max(in_here, step(abs(p.x), 5.35) * step(0.30, -p.z) * step(-p.z, 19.96) * step(p.y, 9.97));
	p = (mat4(vec4(0.532448, 0.429664, 0.729306, 0.000000), vec4(-0.191384, 0.900390, -0.390731, 0.000000), vec4(-0.824543, 0.068467, 0.561642, 0.000000), vec4(-149.751492, -46.232272, -104.211042, 1.000000)) * vec4(at, 1.0)).xyz;
	in_here = max(in_here, step(abs(p.x), 5.20) * step(43.40, -p.z) * step(-p.z, 56.60) * step(p.y, 7.45));
	return in_here;
}
