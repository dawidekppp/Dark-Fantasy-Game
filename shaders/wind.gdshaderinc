global uniform float wind_strength;
global uniform vec2 wind_dir;
global uniform float wind_time;
global uniform vec3 focus_position;
global uniform float tree_mesh_distance;

// Slow bend of the whole plant, k = 0 at the ground and 1 at the top.
vec3 wind_bend(vec3 world_origin, float k, float amount) {
	float phase = dot(world_origin.xz, vec2(0.031, 0.027));
	float gust = 0.55 + 0.45 * sin(wind_time * 0.45 + phase * 0.7) + 0.2 * sin(wind_time * 1.3 + phase * 3.0);
	float s = wind_strength * gust * amount * k * k;
	return vec3(wind_dir.x * s, -s * 0.12, wind_dir.y * s);
}
