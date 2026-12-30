// The hour and the weather, as paint sees them. scripts/weather.gd sets every one of these.
// Colours here are plain amounts of light, so they never go through paint_in.

#ifndef HOUR
#define HOUR

global uniform vec3 sun_direction; // points towards the light: the sun by day, the moon at night
global uniform vec3 light_above; // what the open sky gives to something that faces up
global uniform vec3 light_below; // and to something that faces down
global uniform vec3 light_under; // the same, from the water around you below the surface
global uniform vec3 light_sun; // the sun or the moon itself
global uniform vec4 night; // how dark it is, how strongly the plankton glows, how wet everything is, and a flash of lightning
global uniform float flat_light; // the browser version lights its evenings more softly. 1 is all of that

global uniform vec3 sun_at; // where the sun is to be seen, even when it is down
global uniform vec3 moon_at;
global uniform vec3 sky_top;
global uniform vec3 sky_middle;
global uniform vec3 sky_low;
global uniform vec4 sky_glow; // round the sun. The last number spreads it along the horizon
global uniform vec3 cloud_lit;
global uniform vec3 cloud_dark;
global uniform vec4 cloud_glow; // clouds near the sun
global uniform vec4 cloud_grow; // how far each kind of cloud has grown: evening, fair weather, storm. Then the first evening's painting
global uniform vec4 cloud_turn; // how far round each has drifted. The last one turns the stars
global uniform vec4 storm_at; // which way the squall is, how high its cloud stands, and how narrow it is
global uniform vec4 bolt; // lightning: which way, how bright and which shape. Then how much of a rainbow there is
global uniform vec4 squall; // where the rain is falling: the middle, how far it reaches, and how hard
global uniform vec4 foul; // a storm: how hard it is, how far its swell has built up, how much thicker the air is, and the strange light before it

global uniform vec4 wall; // the cloud of a storm: how much of it is there, how far it has covered the sky, how high it stands before that, and how clean the air is after it

global uniform vec3 sky_haze; // the far distance

global uniform vec3 sea_tint; // the colour of deep water
global uniform vec3 sea_shoal; // and of shallow water
global uniform vec4 sea_mirror; // how bright the sky is in it, and how far that is pulled towards sea green
global uniform vec4 sea_glint; // the path of the sun or the moon, and how plain it is
global uniform vec4 wind; // x and z in metres a second, then how far the gusts have travelled that way

// White water. It is as bright as the day, and at night the plankton in it lights up.
vec3 hour_foam(vec3 foam) {
	vec3 day = clamp((light_above + light_sun * 0.55) * vec3(0.97, 1.14, 1.49), vec3(0.0), vec3(1.0));
	return foam * day + vec3(0.09, 0.62, 0.56) * night.y;
}

#endif
