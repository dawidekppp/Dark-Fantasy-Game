shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 a = texture(noise_tex, wpos.xz * 0.018).rgb;
	vec3 b = texture(noise_tex, wpos.xz * 0.11).rgb;
	float crack = smoothstep(0.035, 0.0, abs(a.r - 0.5)) + smoothstep(0.03, 0.0, abs(b.g - 0.5)) * 0.6;
	float drift = smoothstep(0.46, 0.72, a.g * 0.65 + b.r * 0.35);
	vec3 ice = mix(vec3(0.07, 0.15, 0.19), vec3(0.22, 0.34, 0.39), b.b);
	ALBEDO = mix(ice + crack * 0.25, vec3(0.74, 0.78, 0.83), drift);
	ROUGHNESS = mix(0.16 + b.r * 0.15, 0.8, drift);
	vec3 n = texture(normal_tex, wpos.xz * 0.12).rgb * 2.0 - 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(n.x * 0.12, 1.0, n.y * 0.12)), 0.0)).xyz);
}
