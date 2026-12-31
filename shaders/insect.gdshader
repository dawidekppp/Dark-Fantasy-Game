shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// One insect is two triangles pairs. Everything it does happens here: it wanders round the middle of its swarm, beats its
// wings, and rises when the swarm is frightened.
uniform float spread = 3.0;
uniform float pace = 1.0;
uniform float beat = 16.0;
uniform float glow = 0.0;
uniform vec3 tint : source_color = vec3(0.8, 0.6, 0.3);
instance uniform float alarm = 0.0;
instance uniform float amount = 1.0;
varying float lamp;
varying vec3 shade;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float t = TIME * pace * (0.7 + 0.6 * r.x) + r.y * 60.0;
	vec3 c = vec3(sin(t * 0.9 + r.x * 9.0) + 0.45 * sin(t * 2.3 + r.z * 5.0), 0.0, cos(t * 0.7 + r.y * 7.0) + 0.45 * cos(t * 1.9 + r.x * 3.0)) * spread * (0.35 + 0.5 * r.z);
	c.y = 0.35 + (0.5 + 0.5 * sin(t * 1.3 + r.w * 6.0)) * spread * 0.42 * (0.4 + r.w) + alarm * (2.5 + 3.0 * r.x);
	c.xz *= 1.0 + alarm * 1.6;
	float dir = t * 0.8 + r.w * 6.0;
	float a = sin(TIME * beat * (0.8 + 0.4 * r.x) + r.y * 40.0) * 1.05 * step(0.0001, abs(VERTEX.x));
	vec3 v = VERTEX;
	float s = sign(v.x);
	v = vec3(abs(v.x) * cos(a) * s, abs(v.x) * sin(a), v.z);
	v *= step(r.w, amount) * (0.8 + 0.5 * r.z);
	v.xz = mat2(vec2(cos(dir), -sin(dir)), vec2(sin(dir), cos(dir))) * v.xz;
	VERTEX = v + c;
	lamp = glow * smoothstep(0.15, 0.9, sin(TIME * (0.9 + r.x) + r.y * 30.0));
	shade = tint * (0.75 + 0.5 * r.z) * mix(vec3(1.0), vec3(1.15, 0.9, 0.7), r.x);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = length(vec2(p.x, p.y * (1.0 + 0.5 * p.x)));
	if (edge > 1.0) discard;
	ALBEDO = mix(shade, shade * 0.18, smoothstep(0.62, 0.95, edge));
	ROUGHNESS = 0.8;
	EMISSION = shade * lamp * 6.0;
}
