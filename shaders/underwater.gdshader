shader_type spatial;
// The water between the eye and everything else: a quad over the whole screen while the camera is under the surface.
render_mode unshaded, blend_premul_alpha, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, ambient_light_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float level = 0.0;       // height of the surface above the camera
uniform float density = 0.05;
uniform vec3 shallow = vec3(0.05, 0.14, 0.15);
uniform vec3 deep = vec3(0.004, 0.012, 0.022);
uniform vec3 sun_dir = vec3(0.3, 0.9, 0.2);
uniform vec3 sun = vec3(1.0);
uniform float ink = 0.0;         // 1 = the kraken's cloud
global uniform float wind_time;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float caustic(vec2 p) {
	float a = texture(noise_tex, p * 0.071 + wind_time * vec2(0.010, 0.006)).r;
	float b = texture(noise_tex, p * 0.083 - wind_time * vec2(0.007, 0.011) + 0.37).g;
	return 1.0 - smoothstep(0.0, 0.085, abs(a - b));
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 up = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(d, 1e-7), 1.0);
	vec3 v = up.xyz / up.w;
	float dist = min(length(v), 900.0);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 ray = normalize((INV_VIEW_MATRIX * vec4(v, 0.0)).xyz);
	bool sky_side = false;
	if (ray.y > 0.001) {
		float t = (level - eye.y) / ray.y;
		sky_side = t < dist;
		dist = min(dist, t);
	}
	float T = exp(-(density + ink * 0.35) * dist);
	// Light coming in along the way: bright green near the surface, blue black below.
	float mid = level - (eye.y + ray.y * min(dist, 14.0) * 0.6);
	float lit = exp(-max(mid, 0.0) * 0.062);
	vec3 water = mix(deep, shallow, lit) * (0.72 + 0.28 * ray.y);
	float toward = max(dot(ray, sun_dir), 0.0);
	water += sun * shallow * (0.5 * pow(toward, 5.0)) * lit;
	// Shafts of light: the pattern of the surface, followed down along the sun.
	vec2 slope = sun_dir.xz / max(sun_dir.y, 0.25);
	float shaft = 0.0;
	for (int i = 0; i < 5; i++) {
		float s = min(dist, 26.0) * (float(i) + 0.6) / 5.0;
		vec3 q = eye + ray * s;
		vec2 c = q.xz + slope * (level - q.y);
		shaft += smoothstep(0.50, 0.80, texture(noise_tex, c * 0.045 + wind_time * 0.004).r) * exp(-max(level - q.y, 0.0) * 0.09);
	}
	water += sun * shaft * 0.028 * vec3(0.5, 0.95, 0.9);
	water *= 1.0 - ink * 0.96;
	vec3 add = water * (1.0 - T);
	if (!sky_side) {   // Dancing light on whatever faces up.
		vec3 p = eye + ray * dist;
		vec3 n = normalize(cross(dFdx(p), dFdy(p)));
		float below = level - p.y;
		add += sun * caustic(p.xz + slope * below) * abs(n.y) * 0.075 * exp(-below * 0.13) * T * vec3(0.6, 1.0, 0.9) * (1.0 - ink);
	}
	ALBEDO = add;
	ALPHA = 1.0 - T;
}
