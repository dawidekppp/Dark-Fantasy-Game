shader_type spatial;
// Skin, fur, hide, cloth and metal of people and creatures. Detail is projected from the rest pose, so it sticks to moving bodies.
render_mode cull_back;

global uniform float wetness;
uniform sampler2D detail_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform float detail_scale = 3.0;
uniform float detail_amount = 0.5;
uniform float bump = 0.004;
uniform float bump_range = 40.0;   // metres over which the fine relief fades out
uniform float rough = 0.9;
uniform float metal = 0.0;
uniform float sheen = 0.0;
uniform float wet_amount = 1.0;
uniform vec3 glow : source_color = vec3(0.0);
uniform int tint_slot = 0;   // 0 none, 1 cloth a, 2 cloth b, 3 skin, 4 hair
instance uniform vec4 tint_a : source_color = vec4(1.0);
instance uniform vec4 tint_b : source_color = vec4(1.0);
instance uniform vec4 tint_skin : source_color = vec4(1.0);
instance uniform vec4 tint_hair : source_color = vec4(1.0);
instance uniform float flash = 0.0;   // short red pulse after a hit

varying vec3 rest;
varying vec3 blend;
varying vec3 paint;

void vertex() {
	rest = vec3(UV.x, 1.0 - UV.y, UV2.x);
	float nx = COLOR.a;
	float nz = 1.0 - UV2.y;
	blend = pow(vec3(nx, sqrt(max(0.0, 1.0 - nx * nx - nz * nz)), nz), vec3(4.0));
	paint = COLOR.rgb * COLOR.rgb;
	if (tint_slot == 1) paint *= tint_a.rgb * 1.7;
	else if (tint_slot == 2) paint *= tint_b.rgb * 1.7;
	else if (tint_slot == 3) paint *= tint_skin.rgb;
	else if (tint_slot == 4) paint *= tint_hair.rgb;
}

void fragment() {
	vec3 b = blend / max(blend.x + blend.y + blend.z, 0.001);
	vec3 p = rest * detail_scale;
	float side = dot(texture(detail_tex, vec2(p.z * 0.85 + p.y * 0.5, p.y * 0.85 - p.z * 0.5)), channel);
	float front = dot(texture(detail_tex, vec2(p.x, p.z)), channel);
	float top = dot(texture(detail_tex, vec2(p.x, p.y)), channel);
	float h = side * b.x + front * b.y + top * b.z;
	float fade = clamp(1.0 - (-VERTEX.z) / bump_range, 0.0, 1.0);
	// Bump from the height, without tangents.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * bump * fade;
	NORMAL = normalize(abs(det) * NORMAL - grad);
	float wet = wetness * wet_amount;
	ALBEDO = paint * mix(1.0, 0.45 + 1.1 * h, detail_amount) * (1.0 - 0.3 * wet);
	ALBEDO = mix(ALBEDO, vec3(0.45, 0.03, 0.02), flash * 0.45);
	ROUGHNESS = clamp(rough + (0.5 - h) * 0.15 - 0.35 * wet, 0.08, 1.0);
	METALLIC = metal;
	SPECULAR = 0.35;
	RIM = sheen;
	RIM_TINT = 0.7;
	EMISSION = glow;
}
