shader_type canvas_item;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec3 n = texture(noise_tex, UV * 5.0).rgb;
	vec3 fine = texture(noise_tex, UV * 23.0).rgb;
	vec3 paper = mix(vec3(0.50, 0.42, 0.30), vec3(0.70, 0.61, 0.46), n.r * 0.7 + fine.g * 0.3);
	float m = texture(mask, UV + (n.gb - 0.5) * 0.012).r;
	float seen = smoothstep(0.25, 0.62, m + (fine.r - 0.5) * 0.35);
	vec3 land = texture(TEXTURE, UV).rgb;
	float g = dot(land, vec3(0.3, 0.59, 0.11));
	land = mix(vec3(g), land, 0.78) * (0.65 + paper * 0.72);
	float rim = smoothstep(0.0, 0.35, seen) * smoothstep(1.0, 0.45, seen);
	COLOR = vec4(mix(paper * 0.46, land, seen) * (1.0 - rim * 0.35), 1.0);
}
