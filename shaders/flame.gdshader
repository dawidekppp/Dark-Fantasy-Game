shader_type spatial;
// Camera-facing flame made of scrolling noise. Used by hearths, campfires and the forge.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying float seed;

void vertex() {
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.37, 0.71)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(cross(side, vec3(0.0, 1.0, 0.0)), 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float t = TIME * 0.9 + seed * 17.0;
	float n = texture(noise_tex, vec2(uv.x * 0.32 + seed, uv.y * 0.26 - t * 0.55)).r * 0.65 + texture(noise_tex, vec2(uv.x * 0.7 - seed, uv.y * 0.5 - t * 0.95)).g * 0.35;
	float x = (uv.x - 0.5) * 2.0 + (n - 0.5) * uv.y * 1.3;
	float body = 1.0 - abs(x) / mix(0.80, 0.16, pow(uv.y, 0.8));
	float h = body * 1.1 + (n - 0.55) * 1.6 - uv.y * 0.75;
	float a = smoothstep(0.0, 0.45, h) * smoothstep(0.0, 0.06, uv.y);
	vec3 col = mix(vec3(0.75, 0.10, 0.01), vec3(1.0, 0.46, 0.08), smoothstep(0.1, 0.5, h));
	col = mix(col, vec3(1.0, 0.86, 0.45), smoothstep(0.5, 1.0, h));
	ALBEDO = col * a * 2.6;
}
