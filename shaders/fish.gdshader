shader_type spatial;
// One fish of a shoal. Faces +Z, the tail beats by itself. COLOR.a glows. INSTANCE_CUSTOM: x phase, y pace.
render_mode cull_disabled;
uniform vec3 glow : source_color = vec3(0.10, 0.55, 1.0);
uniform float glow_power = 2.6;
varying vec4 paint;

void vertex() {
	float t = TIME * (5.0 + 9.0 * INSTANCE_CUSTOM.y) + INSTANCE_CUSTOM.x * 40.0;
	float back = clamp(0.35 - VERTEX.z * 1.6, 0.0, 1.6);
	VERTEX.x += sin(t + VERTEX.z * 7.0) * back * back * 0.045;
	paint = vec4(COLOR.rgb * COLOR.rgb, COLOR.a);
}

void fragment() {
	ALBEDO = paint.rgb;
	ROUGHNESS = 0.28;
	SPECULAR = 0.6;
	METALLIC = 0.25;
	EMISSION = glow * paint.a * glow_power;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
