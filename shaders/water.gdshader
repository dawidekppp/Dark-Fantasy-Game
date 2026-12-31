shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Shared by the ocean, lakes and rivers.
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D biome_b : filter_linear, repeat_disable;
uniform bool is_ocean = false;
uniform bool is_river = false;
global uniform float wind_time;
global uniform float wind_strength;
global uniform float storminess;
global uniform vec4 under_tint;
varying vec3 wpos;
varying float crest;

vec3 wave(vec2 p, vec2 dir, float len, float amp, float speed) {
	float k = 6.28318 / len;
	float f = k * (dot(dir, p) - speed * wind_time);
	return vec3(dir.x * amp * cos(f), amp * sin(f), dir.y * amp * cos(f));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	crest = 0.0;
	if (is_ocean) {
		// COLOR.r carries open-water depth so waves die out near the shore and inside the swamp.
		float a = COLOR.r * (0.45 + storminess * 1.9);
		vec3 o = wave(wpos.xz, vec2(0.8, 0.6), 38.0, 0.42 * a, 5.5) + wave(wpos.xz, vec2(0.34, 0.94), 23.0, 0.26 * a, 4.4) + wave(wpos.xz, vec2(-0.5, 0.866), 11.0, 0.12 * a, 3.2);
		wpos += o;
		VERTEX += o;
		crest = o.y;
	}
}

void fragment() {
	vec2 flow_uv = UV * vec2(1.0, 0.22);
	float slope = 1.0 - normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	vec3 n;
	if (is_river) {
		float sp = 0.35 + slope * 2.5;
		n = texture(normal_tex, vec2(flow_uv.x, flow_uv.y - wind_time * 0.07 * sp)).rgb + texture(normal_tex, vec2(flow_uv.x * 1.7 + 0.3, flow_uv.y * 1.9 - wind_time * 0.13 * sp)).rgb - 1.0;
	} else {
		float t = wind_time;
		n = texture(normal_tex, wpos.xz * 0.045 + vec2(t * 0.011, t * 0.008)).rgb + texture(normal_tex, wpos.xz * 0.13 + vec2(-t * 0.02, t * 0.017)).rgb - 1.0;
		n = mix(n, texture(normal_tex, wpos.xz * 0.009 + t * 0.002).rgb * 2.0 - 1.0, 0.35);
	}
	float dist = length(VERTEX);
	float str = (is_ocean ? 0.42 + storminess * 0.4 : 0.22) * (0.5 + 0.5 * wind_strength) / (1.0 + dist * 0.004);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz * (FRONT_FACING || under_tint.a < 0.5 ? 1.0 : -1.0) + vec3(n.x, 0.0, n.y) * str);
	vec2 off = n.xy * 0.035 / (1.0 + dist * 0.06);
	float d0 = texture(depth_tex, SCREEN_UV + off).r;
	vec4 up = INV_PROJECTION_MATRIX * vec4((SCREEN_UV + off) * 2.0 - 1.0, d0, 1.0);
	float depth = VERTEX.z - up.z / up.w;
	if (depth < 0.0) {   // The refracted ray hit something in front of the water.
		off = vec2(0.0);
		d0 = texture(depth_tex, SCREEN_UV).r;
		up = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d0, 1.0);
		depth = VERTEX.z - up.z / up.w;
	}
	float swamp = texture(biome_b, (wpos.xz + 4096.0) / 8208.0).r;
	vec3 absorb = mix(is_ocean ? vec3(0.42, 0.17, 0.13) : vec3(0.60, 0.32, 0.30), vec3(1.5, 1.35, 2.0), swamp);
	vec3 deep = mix(is_ocean ? vec3(0.006, 0.020, 0.026) : vec3(0.010, 0.020, 0.018), vec3(0.018, 0.019, 0.008), swamp);
	vec3 T = exp(-absorb * depth);
	if (is_ocean) {   // What lies deep gets less light, however steeply one looks at it.
		float under = wpos.y - (INV_VIEW_MATRIX * vec4(up.xyz / up.w, 1.0)).y;
		T *= exp(-max(under, 0.0) * vec3(0.30, 0.17, 0.15));
	}
	vec3 behind = textureLod(screen_tex, SCREEN_UV + off, clamp(depth * 0.5, 0.0, 3.0)).rgb;
	float fn = texture(noise_tex, wpos.xz * 0.22 + n.xy * 0.08).r * 0.6 + texture(noise_tex, wpos.xz * 0.07 - wind_time * 0.01).g * 0.4;
	float foam = 0.0;
	if (is_ocean) {
		// Two lines of surf roll in; behind them only torn streaks are left.
		float roll = fract(depth * 0.55 + wind_time * 0.16 + fn * 0.35);
		float lines = smoothstep(0.55, 0.95, roll) * smoothstep(1.0, 0.95, roll) * smoothstep(1.9, 0.5, depth);
		float lace = smoothstep(0.7, 0.0, depth) * smoothstep(0.50, 0.68, fn) * 0.7;
		foam = max(lines * smoothstep(0.30, 0.60, fn), lace) * smoothstep(0.0, 0.10, depth) * (1.0 - swamp) * 0.85;
		foam = max(foam, smoothstep(0.55, 1.5, crest) * smoothstep(0.5, 0.75, fn) * storminess);
	} else if (is_river) {
		float rapid = smoothstep(0.04, 0.45, slope);
		float s = texture(noise_tex, vec2(flow_uv.x * 1.3, flow_uv.y * 0.7 - wind_time * 0.22 * (0.4 + rapid))).r;
		foam = max(rapid * smoothstep(0.42, 0.72, s), smoothstep(0.35, 0.0, depth) * smoothstep(0.5, 0.7, s) * 0.5);
	} else {
		foam = smoothstep(0.25, 0.0, depth) * smoothstep(0.55, 0.7, fn) * 0.35;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	float edge = smoothstep(0.0, 0.18, depth);
	ALBEDO = mix(deep * 2.2, vec3(0.62, 0.66, 0.66) * (is_river ? 0.6 : 1.0), foam);
	EMISSION = behind * T * (1.0 - foam) * (1.0 - fres * 0.9);
	ROUGHNESS = mix(1.0, mix(0.07 + dist * 0.00012, 0.7, foam), edge);
	SPECULAR = 0.5 * edge;
	if (!FRONT_FACING && under_tint.a > 0.5) {   // The backs of high waves are not the surface seen from below.
		// From below: the sky only shows through a round window overhead, the rest mirrors the water.
		float c = abs(dot(normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz), wn));
		vec3 sky = textureLod(screen_tex, clamp(SCREEN_UV + n.xy * 0.09, vec2(0.002), vec2(0.998)), 1.5).rgb;
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		EMISSION = mix(under_tint.rgb * (1.1 + 1.6 * abs(n.x)), sky * vec3(0.80, 0.97, 0.96), smoothstep(0.46, 0.74, c));
	}
}
