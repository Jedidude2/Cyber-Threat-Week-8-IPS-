// The shape of the sea. scripts/sea.gd owns these numbers and works out the same waves for the physics,
// so what you see and what the ship floats on always agree.

global uniform mat4 sea_waves_a; // one wave per column: direction x wave number (xy), height (z), phase (w)
global uniform mat4 sea_waves_b;
global uniform mat4 sea_shelters; // calm water round eight places, one in each column: x, z, inner radius, outer radius
global uniform mat4 sea_shelters_b;
global uniform vec4 sea_shelter_least; // how much of the wave is left right at each of them
global uniform vec4 sea_shelter_least_b;

float sea_calm(vec2 p) {
	float least = 1.0;
	for (int i = 0; i < 4; i++) {
		vec4 s = sea_shelters[i], t = sea_shelters_b[i];
		least = min(least, mix(sea_shelter_least[i], 1.0, smoothstep(s.z, s.w, distance(p, s.xy))));
		least = min(least, mix(sea_shelter_least_b[i], 1.0, smoothstep(t.z, t.w, distance(p, t.xy))));
	}
	return least;
}

// 1 close to land, 0 out at sea.
float sea_beach(vec2 p) {
	float most = 0.0;
	for (int i = 0; i < 4; i++) {
		vec4 s = sea_shelters[i], t = sea_shelters_b[i];
		most = max(most, 1.0 - smoothstep(s.z + 8.0, s.z + 18.0, distance(p, s.xy)));
		most = max(most, 1.0 - smoothstep(t.z + 8.0, t.z + 18.0, distance(p, t.xy)));
	}
	return most;
}

// Adds one wave. Short waves fade out in the distance so the horizon does not shimmer.
void sea_add(vec4 w, vec2 p, float far, float calm, inout vec3 move, inout vec3 along_x, inout vec3 along_z) {
	float k = length(w.xy);
	float len = 6.2831853 / max(k, 0.0001);
	float a = w.z * calm * (1.0 - smoothstep(len * 5.0, len * 13.0, far));
	vec2 dir = w.xy / max(k, 0.0001);
	float t = dot(w.xy, p) + w.w;
	float s = sin(t), c = cos(t);
	move += vec3(-dir.x * a * s, a * c, -dir.y * a * s);
	along_x += vec3(-dir.x * w.x * a * c, -w.x * a * s, -dir.y * w.x * a * c);
	along_z += vec3(-dir.x * w.y * a * c, -w.y * a * s, -dir.y * w.y * a * c);
}

// The same as sea_move, for somebody who knows already how calm it is there.
vec3 sea_move_in(vec2 p, float far, float calm, out vec3 normal) {
	vec3 move = vec3(0.0);
	vec3 along_x = vec3(1.0, 0.0, 0.0);
	vec3 along_z = vec3(0.0, 0.0, 1.0);
	for (int i = 0; i < 4; i++) {
		sea_add(sea_waves_a[i], p, far, calm, move, along_x, along_z);
		sea_add(sea_waves_b[i], p, far, calm, move, along_x, along_z);
	}
	normal = normalize(cross(along_z, along_x));
	return move;
}

// How far the still water at p has been moved by the waves, and which way the surface faces there.
vec3 sea_move(vec2 p, float far, out vec3 normal) {
	return sea_move_in(p, far, sea_calm(p), normal);
}
