shader_type spatial;
// Jellyfish: the bell pumps, the threads trail behind.
render_mode cull_disabled, depth_draw_always;
varying vec4 paint;
varying float up;

void vertex() {
	float t = TIME * 1.5 + INSTANCE_CUSTOM.x * 20.0;
	float pump = sin(t) * 0.5 + 0.5;
	float rim = smoothstep(0.34, -0.02, VERTEX.y);
	VERTEX.xz *= 1.0 - 0.28 * pump * rim * step(-0.05, VERTEX.y);
	float low = max(-VERTEX.y, 0.0);
	VERTEX.x += sin(t * 0.8 + low * 2.6) * low * 0.13;
	VERTEX.z += cos(t * 0.7 + low * 2.2) * low * 0.11;
	VERTEX.y *= 1.0 + 0.12 * pump * step(0.0, VERTEX.y);
	up = VERTEX.y;
	paint = vec4(COLOR.rgb * COLOR.rgb, COLOR.a);
}

void fragment() {
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = paint.rgb;
	EMISSION = paint.rgb * (0.12 + 0.5 * edge) * paint.a;
	ALPHA = clamp(0.30 + 0.55 * edge, 0.0, 0.9);
	ROUGHNESS = 0.2;
}
