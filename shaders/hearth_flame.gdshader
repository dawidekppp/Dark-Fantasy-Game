shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
instance uniform float offset = 0.0;
void vertex() {
	// Turns around the vertical axis towards the camera.
	vec3 pos = MODEL_MATRIX[3].xyz;
	vec3 to = INV_VIEW_MATRIX[3].xyz - pos; to.y = 0.0; to = normalize(to);
	vec3 side = cross(vec3(0.0, 1.0, 0.0), to);
	float s = length(MODEL_MATRIX[1].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(pos + (side * VERTEX.x + vec3(0.0, 1.0, 0.0) * VERTEX.y) * s, 1.0);
}
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float t = TIME * 1.1 + offset * 7.0;
	float n = texture(noise_tex, vec2(uv.x * 0.45 + offset, uv.y * 0.35 - t * 0.55)).r * 0.65 + texture(noise_tex, vec2(uv.x * 0.9 - offset, uv.y * 0.7 - t)).g * 0.35;
	float x = (uv.x - 0.5) * 2.0 + (n - 0.5) * uv.y * 1.1;
	float shape = (1.0 - smoothstep(0.0, 0.75 * (1.0 - uv.y * 0.85), abs(x))) * smoothstep(0.0, 0.08, uv.y);
	float f = clamp(shape * 1.5 - uv.y * 0.9 + (n - 0.5) * 1.2, 0.0, 1.0);
	ALBEDO = mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.72, 0.28), f) * f * f * 3.2;
}
