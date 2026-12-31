shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Kelp, seagrass, corals, sponges. `sway` 0 = stone coral, 1 = kelp. Bends more the higher above its foot.
uniform vec3 tint : source_color = vec3(0.4);
uniform float sway = 0.5;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
global uniform float wind_time;
varying float h;
varying vec3 wp;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	h = max(VERTEX.y, 0.0);
	float ph = dot(foot.xz, vec2(0.13, 0.17));
	float t = TIME * 0.55;
	float amp = sway * min(h * 0.13, 1.1) * (0.8 + 0.4 * sin(t * 0.31 + ph));
	vec3 off = vec3(sin(t + ph - h * 0.32) + 0.4 * sin(t * 2.3 + h * 0.9), 0.0, 0.7 * cos(t * 0.83 + ph * 1.7 - h * 0.27)) * amp;
	VERTEX += (vec4(off, 0.0) * MODEL_MATRIX).xyz / max(dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), 0.01);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = texture(noise_tex, wp.xz * 0.35 + wp.y * 0.23).r;
	float fine = texture(noise_tex, vec2(wp.x + wp.z, wp.y) * 1.7).g;
	vec3 c = tint * (0.45 + 0.9 * n) * (0.7 + 0.6 * fine);
	if (sway > 0.5) c *= mix(0.55, 1.35, smoothstep(0.0, 3.0, h));
	else c = mix(c, c * 1.5 + 0.03, smoothstep(0.0, 0.7, h) * 0.5);
	ALBEDO = c;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	BACKLIGHT = c * sway * 0.9;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
