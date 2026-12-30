shader_type spatial;
render_mode diffuse_burley;
#include "wind.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tree_height = 0.0;
global uniform float wetness;
global uniform float snow_cover;
varying float up;
varying float height_m;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height_m = VERTEX.y;
	if (tree_height > 0.0) {
		wp += wind_bend(origin, clamp(VERTEX.y / tree_height, 0.0, 1.0), tree_height * 0.022);
		if (distance(origin.xz, focus_position.xz) > tree_mesh_distance) { wp = origin - vec3(0.0, 60.0, 0.0); }
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	a *= mix(0.62, 1.0, smoothstep(-0.2, 1.4, height_m));
	a = mix(a, vec3(0.72, 0.76, 0.8), snow_cover * smoothstep(0.35, 0.8, up));
	ALBEDO = a * mix(1.0, 0.6, wetness);
	ROUGHNESS = mix(0.92, 0.55, wetness);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.4;
}
