shader_type spatial;
render_mode diffuse_burley;
// Triplanar rock with moss on top; snow replaces the moss in the cold.
uniform sampler2DArray ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float layer = 3.0;
uniform float cover_layer = 7.0;
uniform float always_snow = 0.0;
uniform float sky = 1.0;      // How much light of the open sky arrives; below 1 nothing grows or settles here either.
global uniform float wetness;
global uniform float snow_cover;
varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec4 tri(sampler2DArray t, vec3 p, vec3 b, float l) {
	return texture(t, vec3(p.zy, l)) * b.x + texture(t, vec3(p.xz, l)) * b.y + texture(t, vec3(p.xy, l)) * b.z;
}

void fragment() {
	vec3 b = pow(abs(wn), vec3(4.0));
	b /= b.x + b.y + b.z;
	vec4 a = tri(ground_albedo, wpos * vec3(1.0, layer > 5.0 ? -1.0 : 1.0, 1.0) * (layer > 5.0 ? 0.13 : 0.32), b, layer);
	vec4 n = tri(ground_normal, wpos * vec3(1.0, layer > 5.0 ? -1.0 : 1.0, 1.0) * (layer > 5.0 ? 0.13 : 0.32), b, layer);
	float top = smoothstep(0.55, 0.85, wn.y + (a.a - 0.5) * 0.5);
	top *= step(0.99, sky);
	float cold = max(max(snow_cover, always_snow), smoothstep(270.0, 330.0, wpos.y));
	vec3 cover = mix(texture(ground_albedo, vec3(wpos.xz * 0.25, cover_layer)).rgb, texture(ground_albedo, vec3(wpos.xz * 0.25, 4.0)).rgb, step(0.5, cold));
	ALBEDO = mix(a.rgb * tint, cover, top * mix(0.55, 1.0, cold)) * mix(1.0, 0.6, wetness);
	ROUGHNESS = mix(n.b, 0.4, wetness * 0.8);
	vec2 t = n.rg * 2.0 - 1.0;
	vec3 w = normalize(wn + vec3(t.x, t.y, t.x) * 0.7 * (1.0 - top * 0.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
	AO = n.a * sky;
	AO_LIGHT_AFFECT = 0.3;
}
