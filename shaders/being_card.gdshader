shader_type spatial;
// Tufts of fur and hair that break up the outline of a body.
render_mode cull_disabled;

global uniform float wetness;
uniform sampler2D card_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform int tint_slot = 0;
// Same order as in being.gdshader: a mesh that uses both needs matching slots.
instance uniform vec4 tint_a : source_color = vec4(1.0);
instance uniform vec4 tint_b : source_color = vec4(1.0);
instance uniform vec4 tint_skin : source_color = vec4(1.0);
instance uniform vec4 tint_hair : source_color = vec4(1.0);
instance uniform float flash = 0.0;
varying vec3 paint;

void vertex() {
	paint = COLOR.rgb * COLOR.rgb;
	if (tint_slot == 1) paint *= tint_a.rgb;
	else if (tint_slot == 2) paint *= tint_b.rgb;
	else if (tint_slot == 3) paint *= tint_skin.rgb;
	else if (tint_slot == 4) paint *= tint_hair.rgb;
}

void fragment() {
	vec4 t = texture(card_tex, UV);
	float d = -VERTEX.z;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = mix(0.5, 0.22, clamp(d / 25.0, 0.0, 1.0));   // Keeps thin hair from vanishing far away.
	ALBEDO = mix(paint * (0.4 + 0.85 * t.r) * (1.0 - 0.3 * wetness), vec3(0.45, 0.03, 0.02), flash * 0.45);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.85 - 0.3 * wetness;
	SPECULAR = 0.25;
	RIM = 0.25;
	RIM_TINT = 0.8;
}
