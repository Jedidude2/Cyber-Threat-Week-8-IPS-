// The shape of the sea. scripts/sea.gd owns these numbers and works out the same waves for the physics,
// so what you see and what the ship floats on always agree.

global uniform mat4 sea_waves_a; // one wave per column: direction x wave number (xy), height (z), phase (w)
global uniform mat4 sea_waves_b;
global uniform vec4 sea_shelter; // calm water round the island: x, z, inner radius, outer radius
global uniform float sea_shelter_floor; // how much of the wave is left right at the island

float sea_calm(vec2 p) {
	return mix(sea_shelter_floor, 1.0, smoothstep(sea_shelter.z, sea_shelter.w, distance(p, sea_shelter.xy)));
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

// How far the still water at p has been moved by the waves, and which way the surface faces there.
vec3 sea_move(vec2 p, float far, out vec3 normal) {
	vec3 move = vec3(0.0);
	vec3 along_x = vec3(1.0, 0.0, 0.0);
	vec3 along_z = vec3(0.0, 0.0, 1.0);
	float calm = sea_calm(p);
	for (int i = 0; i < 4; i++) {
		sea_add(sea_waves_a[i], p, far, calm, move, along_x, along_z);
		sea_add(sea_waves_b[i], p, far, calm, move, along_x, along_z);
	}
	normal = normalize(cross(along_z, along_x));
	return move;
}
